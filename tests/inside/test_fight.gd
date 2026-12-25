extends GadgetReal
## The things in the rooms in a fight: with the real exo, its gadgets and the real buildings.

const DUMMY := preload("res://core/standins/dummy_robot.gd")

var ins: CityInside

func run() -> void:
	await _begin()
	var only := str(Game.args.get("part", ""))
	for part: String in ["_quiet", "_run_through", "_jab", "_hook_wall", "_hook_ceiling", "_palm_throw", "_blast_all", "_floor_goes", "_wall_goes", "_acts", "_rubble", "_eaten", "_sways", "_settles", "_cheap"]:
		if only == "" or part.trim_prefix("_") in only.split(","): await call(part)
		if Game.args.has("show"): print("   kept after %s: " % part, Wreck._kept.keys().map(func(b: Variant) -> String: return "%s %s x%d" % [b.kind.id, b.is_inside_tree(), Wreck._kept[b]] if b is InsideThing else str(b)))
	await all_done()

func _begin() -> void:
	caught = PlayCatch.new(); OS.add_logger(caught)
	place = Node3D.new(); add_child(place); Game.arena = place
	place.add_child((load("res://city/city.tscn") as PackedScene).instantiate())
	await ticks(3)
	ins = CityInside.me
	exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	place.add_child(exo)
	exo.brain = func(i: ExoInput, _dt: float) -> void:
		for p: StringName in [&"move", &"jump", &"thrust", &"grapple", &"pile", &"plate", &"turn"]: i.set(p, want.get(p))
	belt = exo.belt as GadgetBelt

## The exo stands at a place of a building's own space and looks at another one.
func stand(id: StringName, at: Vector3, to: Vector3, wait := 40) -> void:
	var xf: Transform3D = CityFrame.made[id].p.xf
	want.clear()
	exo.respawn(Transform3D(Basis.looking_at((xf * to - xf * at) * Vector3(1, 0, 1), Vector3.UP), xf * at))
	await ticks(4); look(xf * to); await ticks(wait)

func inside_of(id: StringName) -> Vector3: return CityFrame.made[id].p.xf.affine_inverse() * exo.global_position

## The nearest things of these kinds, from a place of a building's own space.
func near_(id: StringName, at: Vector3, kinds: Array[StringName], most := 9.0) -> Array[int]:
	var p: Vector3 = CityFrame.made[id].p.xf * at; var out: Array[int] = []
	for i in ins._bits_from:
		if ins.state[i] != CityInside.GONE and ins.kind[i].id in kinds and ins.at[i].origin.distance_to(p) < most: out.append(i)
	out.sort_custom(func(a: int, b: int) -> bool: return ins.at[a].origin.distance_squared_to(p) < ins.at[b].origin.distance_squared_to(p))
	return out

func mid(i: int) -> Vector3:
	var k := ins.kind[i]; var x: Transform3D = ins.body[i].global_transform if ins.body[i] else ins.at[i]
	return x * Vector3(0, k.top * 0.5 if k.hold != InsideKind.CEILING else k.top - k.half.y, 0)

## Somewhere to stand from where the thing is in plain sight, or INF.
func spot_for(i: int, far: float) -> Vector3:
	var m := mid(i)
	for d: float in [far, far * 0.8, far * 1.25]:
		for n in 12:
			var a := TAU * n / 12; var p := m + Vector3(sin(a), 0, cos(a)) * d
			var down := exo.ray(p, p + Vector3.DOWN * 9.0, Layers.WORLD)
			if down.is_empty() or down.normal.y < 0.9 or down.position.y > m.y - 0.4: continue
			var feet: Vector3 = down.position + Vector3.UP * 0.05
			if not exo.fits(feet): continue
			var eye := feet + Vector3.UP * 2.1; var see := exo.ray(eye, m, Layers.WORLD | Layers.LOOSE)
			if see.is_empty() or see.collider == ins.body[i] or (see.position as Vector3).distance_to(m) < 0.7: return feet
	return Vector3.INF

func go_to(feet: Vector3, at: Vector3, wait := 30) -> void:
	want.clear()
	exo.respawn(Transform3D(Basis.looking_at((at - feet) * Vector3(1, 0, 1), Vector3.UP), feet))
	await ticks(4); look(at); await ticks(wait); look(at)

# ----------------------------------------------------------------

func _quiet() -> void:
	await stand(&"tower", Vector3(-10.5, 9.3, 7.6), Vector3(10, 10.6, 7.6), 90)
	check(ins.resting.size() > 30, "What is in reach has a body (%d things)" % ins.resting.size())
	check(ins.awake.is_empty() and Wreck.moving.is_empty(), "and sleeps: nothing moves before somebody touches it (%d awake)" % ins.awake.size())
	var far := 0.0
	for t in ins.resting: if not t.freeze: far = maxf(far, Vector2(t.global_position.x - exo.global_position.x, t.global_position.z - exo.global_position.z).length() if absf(t.global_position.y - exo.global_position.y) < 3.0 and absf((t.global_position - exo.eye.eye_now()).normalized().dot(exo.eye.forward())) < 0.9 else 0.0)
	check(far < CityInside.BODY_OUT + 1.0, "What is farther away has none (the farthest is %.1f m away)" % far)

func _run_through() -> void:
	await stand(&"tower", Vector3(-16.6, 9.3, 10.5), Vector3(10, 10.8, 10.5))
	want.move = Vector2(0, 1)
	var most := 0; var slow := 99.0
	for n in 130:
		await ticks(1)
		most = maxi(most, ins.awake.size())
		if n > 30: slow = minf(slow, flat_speed())
	want.move = Vector2.ZERO
	var p := inside_of(&"tower")
	check(p.x > 1.0 and slow > 5.0, "Desks and chairs do not stop the exo (%.1f m in 2 s, never slower than %.1f m/s)" % [p.x + 16.6, slow])
	check(most > 12, "and they fly to the sides (%d at once)" % most)
	check(most <= CityInside.MOST_AWAKE + 40, "but never too many at once")

func _jab() -> void:
	var kinds: Array[StringName] = [&"desk", &"cabinet", &"shelf", &"sofa", &"copier", &"vending", &"locker", &"counter"]
	var most := 0; var said := PackedStringArray(); var tried := 0; var bits := 0
	for k in kinds:
		for i in near_(&"tower", Vector3(0, 13.8, 0), [k], 40.0).slice(0, 12):
			var spot := spot_for(i, 2.4)
			if spot == Vector3.INF: continue
			await go_to(spot, mid(i))
			if ins.body[i] == null or exo.aim(4.0).get("collider") != ins.body[i]: continue
			tried += 1; var n := 0; var x := ins.at[i].origin
			for go in 12:                                # what flew in between takes some: only the jabs it felt count
				var was: float = ins.body[i].hp if ins.body[i] else 0.0
				look(mid(i)); await click(&"pile", 3); await ticks(28)
				if ins.state[i] == CityInside.GONE: n += 1; break
				if ins.body[i] and ins.body[i].hp < was: n += 1
			if ins.state[i] != CityInside.GONE: n = 99
			most = maxi(most, n); said.append("%s %d" % [k, n])
			for j in range(ins._bits_from, ins.kind.size()): if ins.state[j] != CityInside.GONE and ins.at[j].origin.distance_to(x) < 8.0: bits += 1
			break
	check(tried >= 6 and most <= 3, "One to three jabs break a piece of furniture (%s)" % ", ".join(said))
	check(bits >= tried * 3, "into pieces that lie about (%d)" % bits)

func _hook_wall() -> void:
	var done := 0; var tried := 0
	for i in near_(&"tower", Vector3(0, 11.0, 0), [&"tv_wall", &"picture_a", &"picture_b", &"picture_c"], 60.0):
		var spot := spot_for(i, 6.0)
		if spot == Vector3.INF: continue
		await go_to(spot, mid(i))
		if exo.aim(20.0).get("collider") != ins.body[i]: continue      # something flew in between
		tried += 1
		want.grapple = true; await ticks(35)
		if ins.state[i] == CityInside.GONE or (ins.body[i] and not ins.body[i].freeze): done += 1
		else: print("   still hangs: %s at %s, the hook is in %s" % [ins.kind[i].id, str(ins.at[i].origin), exo.grapple.grip.body if exo.grapple.grip else null])
		want.grapple = false; await ticks(6)
		if tried == 3: break
	check(tried > 0 and done == tried, "The hook tears a screen or a picture off the wall (%d of %d)" % [done, tried])

func _hook_ceiling() -> void:
	var done := 0; var tried := 0; var seen := {}
	for i in ins._bits_from:
		var k := ins.kind[i]
		if k.hold != InsideKind.CEILING or seen.has(k.id) or ins.state[i] == CityInside.GONE: continue
		var spot := spot_for(i, 6.0)
		if spot == Vector3.INF: continue
		await go_to(spot, mid(i))
		if exo.aim(20.0).get("collider") != ins.body[i]: continue
		seen[k.id] = true; tried += 1
		if Game.args.has("show"): var see := exo.aim(20.0); print("   %s: %.1f m away, sees %s at %.1f m, its body %s" % [k.id, exo.chest().distance_to(mid(i)), see.get("collider"), exo.eye.eye_now().distance_to(see.get("position", Vector3.ZERO)), ins.body[i]])
		want.grapple = true; await ticks(60)
		var down := ins.state[i] == CityInside.GONE or (ins.body[i] and not ins.body[i].freeze)
		if down: done += 1
		else: print("   still hangs: %s of %d kg at %s, hook state %s, exo %.1f m/s" % [k.id, k.mass, str(ins.at[i].origin), exo.grapple.state, exo.velocity.length()])
		want.grapple = false; await ticks(6)
	check(tried > 3 and done == tried, "The hook brings down what hangs from a ceiling: lamps, clocks, signs (%d of %d)" % [done, tried])

func _palm_throw() -> void:
	await stand(&"tower", Vector3(-3.5, 23.1, 10.5), Vector3(-10.5, 24.0, 10.5), 30)
	var foe: RigidBody3D = DUMMY.new(); place.add_child(foe)
	foe.global_position = CityFrame.made[&"tower"].p.xf * Vector3(-13.0, 23.1, 7.4); foe.freeze = true
	press(&"guard"); await ticks(70)
	var n := belt.palm.held.size()
	check(n >= 2, "The open palm takes chairs and tables (%d)" % n)
	look(foe.global_position + Vector3.UP * 1.8); await ticks(6); look(foe.global_position + Vector3.UP * 1.8)
	var was: float = foe.hull
	press(&"guard", false)
	for q in 50:
		await ticks(1)
		if Game.args.has("show") and q % 5 == 2: print("   throw tick %d: " % q, ins.awake.filter(func(t: InsideThing) -> bool: return t.linear_velocity.length() > 5.0).map(func(t: InsideThing) -> String: return "%s %.0f m/s %.1f m off" % [t.kind.id, t.linear_velocity.length(), t.global_position.distance_to(foe.global_position)]))
	check(foe.hull < was - 10.0, "and thrown at a robot they hurt it (%.0f points)" % (was - foe.hull))
	foe.queue_free(); await ticks(2)

func _blast_all() -> void:
	await stand(&"exchange", Vector3(11.0, 27.7, 11.0), Vector3(11, 28.6, -4), 40)
	var at: Vector3 = CityFrame.made[&"exchange"].p.xf * Vector3(11, 28.6, 0.5)
	var list: Array[int] = []
	for i in ins._bits_from: if ins.state[i] != CityInside.GONE and not ins.kind[i].ghost and ins.at[i].origin.distance_to(at) < 5.0: list.append(i)
	Wreck.blast(at, 6.0, 90.0, 6000.0, null); await ticks(30)
	var moved := 0
	for i in list: if ins.state[i] == CityInside.GONE or (ins.body[i] and ins.body[i].global_position.distance_to(ins.at[i].origin) > 0.3) or ins.awake.has(ins.body[i]): moved += 1
	check(list.size() >= 4 and moved >= list.size() * 0.8, "A blast throws or breaks everything round it (%d of %d)" % [moved, list.size()])

func _floor_goes() -> void:
	await stand(&"tower", Vector3(10.5, 18.5, 10.0), Vector3(3.5, 19.5, 10.5), 40)
	var x: Transform3D = CityFrame.made[&"tower"].p.xf; var hole := AABB(Vector3(-6.4, 17.6, 7.4), Vector3(5.8, 1.0, 6.0)); var list: Array[int] = []
	for i in ins._bits_from:
		var p := x.affine_inverse() * ins.at[i].origin
		if ins.state[i] != CityInside.GONE and p.x > -5.7 and p.x < -1.3 and p.z > 8.1 and p.z < 12.7 and absf(p.y - 18.4) < 1.5 and ins.kind[i].hold != InsideKind.CEILING: list.append(i)
	Wreck.crush(hole, x, 900.0, Vector3.DOWN * 4.0); await ticks(75)
	var fell := 0
	for i in list:
		var y := ins.body[i].global_position.y if ins.body[i] else ins.at[i].origin.y
		if ins.state[i] == CityInside.GONE or y < ins.at[i].origin.y - 0.5 or y < 17.9: fell += 1
		else: print("   stays: %s at %s" % [ins.kind[i].id, str(x.affine_inverse() * ins.at[i].origin)])
	check(list.size() >= 4 and fell == list.size(), "A floor that goes takes along what stood on it (%d of %d)" % [fell, list.size()])

func _wall_goes() -> void:
	var i := -1
	for j in near_(&"halden", Vector3(3, 12, 0), [&"cupboard", &"mirror", &"picture_a", &"picture_b", &"picture_c"], 40.0): i = j; break
	var x := ins.at[i]; var back := x.origin - x.basis.z * 0.1
	exo.respawn(Transform3D(Basis.IDENTITY, back + Vector3(40, -back.y + 0.4, 40))); await ticks(10)
	Wreck.blast(back - x.basis.z * 0.6, 2.4, 400.0, 100.0, null); await ticks(90)
	check(ins.state[i] == CityInside.GONE or ins.hung[i] == 0 or (ins.body[i] and not ins.body[i].freeze), "A wall that goes lets go of what hung on it (%s)" % ins.kind[i].id)

func _acts() -> void:
	# the rack: robots near it stand still for a while
	await stand(&"tower", Vector3(-7.0, 32.3, 7.4), Vector3(-10.5, 33.4, 8.7), 40)
	var rack := near_(&"tower", Vector3(-10.5, 33.0, 8.7), [&"rack"])[0]
	var foe: RigidBody3D = DUMMY.new(); place.add_child(foe); foe.global_position = ins.at[rack].origin + Vector3(1.0, 0.1, -3.0); foe.freeze = true; await ticks(2)
	var shocks: Array[Hit] = []; foe.connect(&"hurt_taken", func(h: Hit) -> void: if h.kind == Hit.SHOCK: shocks.append(h))
	ins.give_body(rack).take_hit(Hit.make(Hit.PILE, 900.0, mid(rack), Vector3.FORWARD, exo)); await ticks(10)
	check(shocks.size() == 1 and shocks[0].stun > 0.8, "A broken server rack stuns the robot beside it, once (%d)" % shocks.size())
	foe.queue_free()
	# a gas bottle: a moment later it blows
	var gas := -1
	for j in ins._bits_from: if ins.kind[j].id == &"gas" and ins.state[j] != CityInside.GONE: gas = j; break
	var spot := ins.at[gas].origin; exo.respawn(Transform3D(Basis.IDENTITY, spot + Vector3(30, 0.4, 0))); await ticks(4)
	var blasts := [0]; var count := func(at: Vector3, _r: float, _a: float, _p: float, _b: Node) -> void: if at.distance_to(spot) < 3.0: blasts[0] += 1
	Wreck.blasted.connect(count)
	ins.give_body(gas).take_hit(Hit.make(Hit.PILE, 900.0, mid(gas), Vector3.FORWARD, exo)); await ticks(3); var at_once: int = blasts[0]; await ticks(20)
	check(at_once == 0 and blasts[0] >= 1, "A gas bottle blows a moment after it was hit (%d)" % blasts[0])
	Wreck.blasted.disconnect(count)
	# the extinguisher: a jet, then quiet
	var jet := -1
	for j in ins._bits_from: if ins.kind[j].id == &"extinguisher" and ins.state[j] != CityInside.GONE: jet = j; break
	var from := ins.at[jet].origin; exo.respawn(Transform3D(Basis.IDENTITY, from + Vector3(0, 0.3, 0) + ins.at[jet].basis.z * 4.0)); await ticks(20)
	var t := ins.give_body(jet); t.take_hit(Hit.make(Hit.PILE, 60.0, mid(jet), Vector3.RIGHT, exo)); var far := 0.0; var kids := t.get_child_count()
	for n in 200:
		await ticks(1)
		if ins.body[jet]: far = maxf(far, ins.body[jet].global_position.distance_to(from))
	check(far > 3.0, "A fire extinguisher that is hit flies about (%.1f m)" % far)
	check(ins.body[jet] == null or (ins.body[jet].burn == 0.0 and ins.body[jet].get_child_count() <= kids), "and falls silent when it is empty")
	# a loudspeaker, an arcade machine, a fuse box: each does its own thing to a robot beside it
	var loud := await _broken_beside(&"speaker", 2.6)
	check(loud.any(func(h: Hit) -> bool: return h.kind == Hit.BLAST and h.push > 1500.0 and h.stun >= 0.9), "A loudspeaker that breaks throws a robot back and stuns it (%d hits)" % loud.size())
	for id: StringName in [&"arcade", &"fusebox"]:
		var bites := await _broken_beside(id, 2.4)
		check(bites.any(func(h: Hit) -> bool: return h.kind == Hit.SHOCK), "%s that breaks shocks a robot" % ("An arcade machine" if id == &"arcade" else "A fuse box"))
	# the car wash: soap first, then current
	var wash: Transform3D = CityFrame.made[&"garage"].p.xf
	exo.respawn(Transform3D(Basis.IDENTITY, wash * Vector3(-4.0, 4.8, 9.0))); await ticks(10)
	var bot: Robot = (load("res://robots/ground/paver.tscn") as PackedScene).instantiate(); bot.transform = wash * Transform3D(Basis.IDENTITY, Vector3(1.0, 4.7, 11.4)); place.add_child(bot); await ticks(2)
	var drum := near_(&"garage", Vector3(0.7, 5.0, 8.6), [&"drum"])[0]
	ins.give_body(drum).take_hit(Hit.make(Hit.PILE, 900.0, mid(drum), Vector3.FORWARD, exo)); await ticks(2)
	check(bot.react.wet > 0.0, "A drum of soap makes the robot beside it wet")
	bot.queue_free(); await ticks(2)

## Breaks the first thing of a kind with a robot `off` metres in front of it. Answers what the robot took.
func _broken_beside(id: StringName, off: float) -> Array[Hit]:
	var i := -1
	for j in ins._bits_from: if ins.kind[j].id == id and ins.state[j] != CityInside.GONE: i = j; break
	var x := ins.at[i]; var foe: RigidBody3D = DUMMY.new(); place.add_child(foe); foe.freeze = true
	foe.global_position = Vector3(x.origin.x, x.origin.y - (1.7 if ins.kind[i].hold == InsideKind.WALL else 0.0), x.origin.z) + x.basis.z * off
	exo.respawn(Transform3D(Basis.IDENTITY, x.origin + x.basis.z * 9.0 + Vector3.UP * 0.3)); await ticks(3)
	var took: Array[Hit] = []; foe.connect(&"hurt_taken", func(h: Hit) -> void: took.append(h))
	ins.give_body(i).take_hit(Hit.make(Hit.PILE, 900.0, mid(i), Vector3.FORWARD, exo)); await ticks(4)
	foe.queue_free(); await ticks(1)
	return took

## Furniture and a piece of broken wall in one heap: whichever is put to sleep alone is woken by the other,
## and the heap costs time for good. So all of it has to go in one tick, whichever tick that is.
func _rubble() -> void:
	var gas := -1; var crates: Array[int] = []
	for j in ins._bits_from:
		if ins.kind[j].id == &"gas" and ins.state[j] != CityInside.GONE and gas < 0: gas = j
		if ins.kind[j].id == &"crate" and ins.state[j] == CityInside.REST and crates.size() < 3: crates.append(j)
	exo.respawn(Transform3D(Basis.IDENTITY, ins.at[gas].origin + Vector3(30, 0.4, 0))); await ticks(4)
	ins.give_body(gas).take_hit(Hit.make(Hit.PILE, 900.0, mid(gas), Vector3.FORWARD, exo)); await ticks(90)
	var walls := Wreck.live.filter(func(d: Debris) -> bool: return d.house and not d.topple and not d.freeze and d.reach < 0.9 and d.kg > 5.0)
	walls.sort_custom(func(p: Debris, q: Debris) -> bool: return p.kg > q.kg)
	var wall: Debris = walls[0]; var foot := exo.global_position + Vector3(4, 0.03, 0); var things: Array[InsideThing] = []
	for n in 3: things.append(ins.give_body(crates[n], true)); things[n].global_transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP * (1.09 * n))
	Wreck.rouse(wall); wall.global_transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP * 3.7); wall.linear_velocity = Vector3.ZERO; wall.angular_velocity = Vector3.ZERO; await ticks(180)
	var slept := [0, 0]
	for odd in 2:
		while Engine.get_physics_frames() & 1 != odd: await ticks(1)
		Wreck.rouse(wall); wall.quiet = 2.0
		for t in things: t.sleeping = false; ins.stir(t); t.slow_for = 2.0
		ins._bedtime = 0.0; ins._watch(1.0 / 60.0)
		slept[odd] = things.filter(func(t: InsideThing) -> bool: return t.sleeping).size() + (1 if wall.sleeping else 0); await ticks(30)
	check(slept == [4, 4], "Three crates and a piece of wall in one stack fall asleep in the same tick (%d and %d of 4)" % slept)
	await ticks(60)
	check(wall.sleeping and things.all(func(t: InsideThing) -> bool: return t.sleeping), "and stay asleep")

## The Paver's hopper swallows what falls into it: the body is freed, and nobody asks the rooms.
func _eaten() -> void:
	await stand(&"tower", Vector3(-10.5, 9.3, 7.6), Vector3(10, 10.6, 7.6), 60)
	var desk := -1; var sat := -1
	for j in near_(&"tower", Vector3(-7.0, 9.3, 7.6), [&"desk", &"desk_white"]): if ins.tops.has(j) and ins.tops[j].size() > 0: desk = j; break
	for j in near_(&"tower", Vector3(-7.0, 9.3, 7.6), [&"chair"]): if ins.carrier[j] < 0: sat = j; break
	var on: PackedInt32Array = ins.tops[desk].duplicate(); var high := ins.at[on[0]].origin.y
	ins.give_body(desk).queue_free()
	ins.give_body(sat, true).queue_free()
	await ticks(60)
	check(ins.state[desk] == CityInside.GONE and ins.state[sat] == CityInside.GONE and ins.row[desk] < 0 and ins.row[sat] < 0, "What a machine swallowed is gone for good, and no longer drawn")
	check(ins.awake.all(func(t: Variant) -> bool: return is_instance_valid(t)) and ins.resting.all(func(t: Variant) -> bool: return is_instance_valid(t)), "and the rooms go on without it")
	check(ins.state[on[0]] == CityInside.GONE or (ins.body[on[0]].global_position.y if ins.body[on[0]] else ins.at[on[0]].origin.y) < high - 0.3, "What stood on it falls down")
	# a real one: a safe into its open hopper
	exo.respawn(Transform3D(Basis.IDENTITY, Vector3(9, 0.3, -24)))
	var bot: Paver = (load("res://robots/ground/paver.tscn") as PackedScene).instantiate(); bot.position = Vector3(0, 0.3, -24); place.add_child(bot); await ticks(30)
	bot.stun(4.0); await ticks(25)
	var safe := -1
	for j in ins._bits_from: if ins.kind[j].id == &"safe" and ins.state[j] == CityInside.REST: safe = j; break
	# Between its flaps already: from higher up it hits the rim of a robot that reels, and rolls off.
	var t := ins.give_body(safe, true); t.global_transform = Transform3D(Basis.IDENTITY, bot.part(&"throat").global_position + Vector3.UP * 1.3); t.linear_velocity = Vector3.DOWN * 3.0
	for n in 120:
		await ticks(1)
		if bot.doing == Paver.JAM: break
	check(bot.doing == Paver.JAM and ins.state[safe] == CityInside.GONE, "A safe in the Paver's open hopper chokes it")
	bot.queue_free(); await ticks(2)

## How far out of its rest a thing hangs just now, degrees.
func _tilt(i: int) -> float: return rad_to_deg(ins.sway.pose(i).basis.y.angle_to(Vector3.UP))

func _sways() -> void:
	# lamps, when something blows up
	await stand(&"tower", Vector3(-10.5, 23.2, 7.6), Vector3(0, 24.4, 7.6), 60)
	var lamps: Array[int] = []
	for c in ins._close: for i in c.hangs: if ins.row[i] >= 0 and ins.kind[i].hold == InsideKind.CEILING and absf(ins.at[i].origin.y - exo.global_position.y - 4.0) < 1.0: lamps.append(i)
	lamps.sort_custom(func(p: int, q: int) -> bool: return ins.at[p].origin.distance_squared_to(exo.global_position) < ins.at[q].origin.distance_squared_to(exo.global_position))
	var rest := ins.at[lamps[0]]; var over := ins.at[lamps[0]].origin
	check(lamps.size() > 2 and not lamps.any(func(i: int) -> bool: return ins.sway._place.has(i)), "Nothing swings by itself (%d lamps near)" % lamps.size())
	Wreck.blast(over + Vector3(3.0, -2.6, 1.0), 2.5, 12.0, 300.0, exo)
	var far := 0.0; var with := true; var many := 0
	for n in 60:
		await ticks(1); far = maxf(far, _tilt(lamps[0])); many = maxi(many, ins.sway.count())
		if ins.body[lamps[0]] and n > 2 and ins.body[lamps[0]].freeze: with = with and ins.body[lamps[0]].transform.basis.y.angle_to(ins.sway.pose(lamps[0]).basis.y) < 0.12
	check(ins.state[lamps[0]] == CityInside.GONE or far > 6.0, "A blast sets the lamps swinging (%.0f degrees, %d at once)" % [far, many])
	check(with and many <= InsideSway.MOST, "and what a hook or a hand gets hold of swings along")
	await ticks(900)
	check(ins.sway.count() == 0 and ins.at[lamps[0]].is_equal_approx(rest), "Fifteen seconds later all of them hang still where they hung")
	# the exo runs through under one
	var one := -1; var from := Vector3.INF
	for j in near_(&"exchange", Vector3(0, 23.0, 0), [&"shade"], 20.0): from = spot_for(j, 5.0); one = j; if from != Vector3.INF: break
	await go_to(from, Vector3(mid(one).x, from.y + 2.1, mid(one).z)); want.move = Vector2(0, 1); far = 0.0
	for n in 80: await ticks(1); far = maxf(far, _tilt(one))
	want.move = Vector2.ZERO
	check(far > 3.0, "The exo rushing by sets a lamp swinging too (%.0f degrees)" % far)
	# the punching bag
	var bag := -1
	for j in ins._bits_from: if ins.kind[j].id == &"bag" and ins.state[j] != CityInside.GONE and spot_for(j, 2.2) != Vector3.INF: bag = j; break
	await go_to(spot_for(bag, 2.2), mid(bag)); await click(&"pile", 3); far = 0.0
	for n in 40: await ticks(1); far = maxf(far, _tilt(bag))
	check(ins.state[bag] == CityInside.BODY and ins.body[bag].freeze and far > 8.0, "A jab makes the punching bag swing, and it stays on its chain (%.0f degrees)" % far)
	var a := Time.get_ticks_usec(); ins._shudder(1.0)
	for q in ins._close: for i in q.hangs: if ins.row[i] >= 0: ins.sway.push(i, Vector3(3, 0, 1))
	var n := ins.sway.count(); a = Time.get_ticks_usec()
	for q in 100: ins.sway.draw(0.016); ins.sway.follow()
	print("   %d of them swinging: %.3f ms a picture" % [n, (Time.get_ticks_usec() - a) / 100000.0])

func _settles() -> void:
	await ticks(60 * 9)
	if Game.args.has("show"):
		for n in 3:
			await ticks(1)
			for t in ins.awake:
				var st := PhysicsServer3D.body_get_direct_state(t.get_rid()); var by := ""
				for c in st.get_contact_count():
					var o := st.get_contact_collider_object(c)
					by += " %s%s" % [(o as InsideThing).kind.id if o is InsideThing else o.name, "" if not o is RigidBody3D else (" asleep" if (o as RigidBody3D).sleeping else " awake %.2f m/s" % (o as RigidBody3D).linear_velocity.length())]
				print("   awake: %s at %s, %.2f m/s, %.2f rad/s, slow for %.1f s, may sleep %s, touches%s" % [t.kind.id, str(t.global_position.snapped(Vector3.ONE * 0.01)), t.linear_velocity.length(), t.angular_velocity.length(), t.slow_for, t.can_sleep, by])
	check(ins.awake.size() <= 2, "Ten seconds later everything lies still (%d awake)" % ins.awake.size())
	check(ins.resting.size() < 400, "and only what is near has a body (%d)" % ins.resting.size())

func _cheap() -> void:
	await stand(&"tower", Vector3(-10.5, 13.9, 0.0), Vector3(10, 14.9, 0.0), 120)
	var a := ins.spent; await ticks(120)
	print("   at rest: %.3f ms a tick" % ((ins.spent - a) / 120.0 / 1000.0))
	check((ins.spent - a) / 120.0 < 600.0, "Standing in a full room costs next to nothing")
	want.move = Vector2(0, 1); a = ins.spent; var worst := 0
	for n in 120: var b := ins.spent; await ticks(1); worst = maxi(worst, ins.spent - b)
	print("   running: %.3f ms a tick, the worst %.3f" % [(ins.spent - a) / 120.0 / 1000.0, worst / 1000.0])
	check(worst < 6000, "and no tick of a run through it is long")
