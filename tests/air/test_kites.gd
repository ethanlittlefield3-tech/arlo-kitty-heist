extends GadgetBench
## The rules of the KITES: seven armoured kites on one cable, and the ways to beat them.

const LINK := Kites.LINK
## From the middle of one kite to the middle of the next with the cable pulled straight.
const APART := LINK + 2.05

var k: Kites
var worst := 0.0
var placing := false  ## a rule moves them by hand


## A player with the Rebound Plate up: nothing gets through.
class Shielded extends "res://core/standins/dummy_exo.gd":
	func take_hit(hit: Hit) -> float:
		hits.append(hit)
		return 0.0


## Reads the clock on either side of the swarm in the tree, to know what its own code costs.
class Clock extends Node:
	var at := 0
	func _physics_process(_dt: float) -> void:
		at = Time.get_ticks_usec()


func run() -> void:
	get_tree().physics_frame.connect(_measure)
	await _pull_one()
	await _grapple()
	await _palm()
	await _into_a_wall()
	await _dead_weight()
	await _on_a_block()
	await _tangle()
	await _resonator()
	await _current()
	await _dart_and_spike()
	await _three_dives()
	await _out_of_step()
	await _plate()
	await _trawl()
	await _ring()
	await _corner()
	await _saws_free()
	await _shut_in()
	await _last_two()
	await _round_the_block()
	check(worst < 1.08, "No cable was ever more than 8 percent too long (worst %.1f %%)" % ((worst - 1.0) * 100.0))


func _measure() -> void:
	if placing or not is_instance_valid(k):
		return
	for c in k.cables:
		if c:
			var far := c.span() / c.length
			if far > 1.07 and far > worst:
				print("        stretched to %.3f in mode %s, step %d, tick %d, cable %d" % [far, Kites.Doing.keys()[k.mode], k.step, Engine.get_physics_frames(), k.cables.find(c)])
			worst = maxf(worst, far)


func fly(at := Vector3(0, 14, -18), warm := 100, walls := false) -> void:
	seed(int(str(Game.args.get("seed", "7"))))
	await set_up()
	exo.hull = 1.0e6
	if walls:
		for p: Vector3 in [Vector3(-36, 17, -36), Vector3(36, 17, -36), Vector3(-36, 17, 36), Vector3(36, 17, 36)]:
			post(p, Vector3(44, 34, 44))
	k = (load("res://robots/air/kites.tscn") as PackedScene).instantiate()
	k.peaceful = true
	k.position = at
	y.add_child(k)
	k.set_target(exo)
	await ticks(warm)


func kill(q: Kites.Kite) -> void:
	q.take_hit(Hit.make(Hit.PILE, 100.0, q.global_position, Vector3.DOWN, exo))


## No kite is further from this one than the cables between them allow.
func on_a_leash(from: Kites.Kite) -> bool:
	for q in k.living():
		if q.global_position.distance_to(from.global_position) > absi(q.place - from.place) * APART * 1.08 + 0.3:
			return false
	return true


func _pull_one() -> void:
	await fly()
	check(k.kites.size() == 7 and k.living().size() == 7 and is_equal_approx(k.hull01(), 1.0), "Seven kites fly on one cable")
	check(k.is_in_group(&"robots") and k.weak_points().size() == 7, "For the display it is one robot with seven weak spots")
	var q: Kites.Kite = k.kites[3]
	var way := Vector3(1, -0.1, 0.0)
	q.tethered(1)
	for i in 270:
		Phys.pull(q, way * 4000.0, q.global_position, 1.0 / 60.0)
		await ticks(1)
	var slow := INF
	for o in k.living():
		slow = minf(slow, o.linear_velocity.dot(way))
	check(slow > 2.0, "Four kilonewtons on one kite drag all seven along (the slowest at %.1f m/s)" % slow)
	await done()


func _grapple() -> void:
	await fly(Vector3(0, 12, -20))
	var q: Kites.Kite = k.kites[4]
	look(q.global_position)
	var g := Grip.from_hit(exo.aim())
	check(g != null and g.is_haulable(), "One kite can be hooked, whatever the swarm weighs")
	g = Grip.on(q, q.global_position)
	belt.haul.begin(g)
	await ticks(100)
	var far: float = q.global_position.distance_to(belt.haul.global_position)
	near(far, belt.haul.length, 1.6, "Pulled in, that one hangs on the grapple")
	check(on_a_leash(q), "And the others hang on it")
	check(k.mode == Kites.Doing.STRAIN or k.mode == Kites.Doing.TANGLED, "They stop attacking and pull away")
	# Wound up and thrown at a wall.
	var wall_ := post(Vector3(0, 10, -40), Vector3(60, 20, 4))
	look(Vector3(0, 6, -38))
	Input.action_press(&"pile")
	var top := 0.0
	for i in 200:
		await ticks(1)
		top = maxf(top, q.linear_velocity.length())
	check(top > 15.0, "The whole chain can be wound up on the grapple (%.0f m/s)" % top)
	belt.haul.release()
	Input.action_release(&"pile")
	# Up to a second and a half until it swings past the aim, then 30 m to go.
	await ticks(210)
	check(k.dead or k.living().size() < 7, "Thrown at a wall, kites die (%d of 7 left)" % (0 if k.dead else k.living().size()))
	check(is_instance_valid(wall_), "The wall is still there")
	await done()


## Which of the seven the palm has.
func in_palm() -> Array:
	return k.kites.filter(func(q: Variant) -> bool: return is_instance_valid(q) and belt.palm.has(q))


func _palm() -> void:
	await fly(Vector3(0, 8, -13), 40)
	Input.action_press(&"palm")
	var most := 0
	var since := 0
	for i in 240:
		if most == 0:
			look(k.center())
		else:
			since += 1
			if since > 90:
				break
		await ticks(1)
		most = maxi(most, in_palm().size())
	check(most == 1, "The magnet palm catches one kite out of the air, never two of a chain (%d)" % most)
	var q: Kites.Kite = in_palm()[0] if in_palm() else k.kites[3]
	check(q.on_hook and q.global_position.distance_to(exo.global_position + Vector3.UP * 2.0) < 5.5, "It hangs in front of the hand (%.1f m)" % q.global_position.distance_to(exo.global_position + Vector3.UP * 2.0))
	check(on_a_leash(q) and k.mode != Kites.Doing.RING and k.mode != Kites.Doing.TRAWL, "And the others pull at it")
	# The grapple takes another one while the hand still holds this one.
	var o: Kites.Kite = k.kites[(q.place + 3) % 7]
	belt.haul.begin(Grip.on(o, o.global_position))
	await ticks(6)
	check(o.on_hook and not q.on_hook and not belt.palm.has(q) and k.is_hauled, "Hooked elsewhere, it slips out of the hand: one hand has the chain")
	await ticks(60)
	check(o.global_position.distance_to(exo.global_position) < 9.0, "And the grapple brings the other one in (%.1f m)" % o.global_position.distance_to(exo.global_position))
	Input.action_release(&"palm")
	await ticks(2)
	belt.haul.drop()
	await ticks(2)
	check(not k.is_hauled and not k.living().any(func(p: Kites.Kite) -> bool: return p.on_hook or p.has_meta(&"no_palm")), "Let go, nobody holds them any more")
	await done()
	# Caught once more, and thrown.
	await fly(Vector3(0, 8, -13), 40)
	Input.action_press(&"palm")
	for i in 240:
		if in_palm():
			break
		look(k.center())
		await ticks(1)
	await ticks(70)
	q = in_palm()[0] if in_palm() else k.kites[3]
	look(Vector3(30, 14, 0))
	await ticks(20)
	Input.action_release(&"palm")
	await ticks(8)
	check(q.linear_velocity.x > 15.0, "Let go, the palm throws that one where you look (%.0f m/s)" % q.linear_velocity.length())
	await ticks(20)
	var slow := INF
	for p in k.living():
		slow = minf(slow, p.linear_velocity.x)
	check(slow > 5.0 and k.core == k.living()[0], "And the chain flies after it (the slowest at %.0f m/s)" % slow)
	await done()
	# Caught and never thrown.
	await fly(Vector3(0, 8, -13), 40)
	Input.action_press(&"palm")
	var held := 0
	for i in 420:
		if in_palm():
			held += 1
		elif held > 0:
			break
		else:
			look(k.center())
		await ticks(1)
	near(held / 60.0, Kites.GRIP_BURNS, 0.4, "Kept in the hand for close to three seconds it goes off in it")
	check(exo.hits.size() == 1 and exo.hits[0].amount == Kites.GRIP_HURT, "That costs a few points")
	var again := 0
	for i in 120:
		await ticks(1)
		again += in_palm().size()
	check(again == 0 and not k.is_hauled, "And for two seconds no palm gets another one")
	Input.action_release(&"palm")
	await done()


func _into_a_wall() -> void:
	await fly()
	var q: Kites.Kite = k.kites[3]
	# To the side on which nobody else is in the way.
	var best := -INF
	var way := Vector3.RIGHT
	for i in 16:
		var d := Vector3(cos(i * TAU / 16.0), 0.0, sin(i * TAU / 16.0))
		var ahead := INF
		for o in k.living():
			if o != q:
				ahead = minf(ahead, (q.global_position - o.global_position).dot(d))
		if ahead > best:
			best = ahead
			way = d
	var w := post(q.global_position + way * (5.0 + maxf(-best, 0.0)), Vector3(24, 24, 1))
	w.look_at(w.global_position + way)
	k.hooked(q, exo, &"grapple")
	for i in 90:
		if not q.alive:
			break
		q.push((way * 18.0 - q.linear_velocity) * q.mass)
		await ticks(1)
	check(not q.alive, "Swung into a wall at 18 m/s a kite dies")
	check(k.kites[2].hp < k.kites[2].max_hp and k.kites[4].hp < k.kites[4].max_hp, "Its spark hurts the ones next to it")
	check(k.kites[0].hp == k.kites[0].max_hp, "But not the far end of the chain")
	await done()


func _dead_weight() -> void:
	await fly()
	for i: int in [1, 2, 3, 4]:
		kill(k.kites[i])
		await ticks(4)
	check(k.living().size() == 3, "Four of seven are dead (%d live)" % k.living().size())
	check(on_a_leash(k.living()[0]), "The dead still hang on the cable")
	var low := [INF, INF, INF]
	var left: Array[Kites.Kite] = k.living().duplicate()
	for i in 420:
		await ticks(1)
		for j in 3:
			low[j] = minf(low[j], left[j].global_position.y)
	check(low.max() < 5.0, "Within seven seconds their weight has pulled the other three down to the street (%.1f m)" % low.max())
	await done()


func _on_a_block() -> void:
	await fly(Vector3(0, 14, -18), 60)
	var q: Kites.Kite = k.kites[3]
	var b := box(q.global_position + Vector3(4, -3, 0), Vector3(1.6, 1.6, 1.6), 6000.0)
	b.gravity_scale = 0.0
	var c := Cable.new()
	y.add_child(c)
	c.link(Grip.on(b, b.global_position), Grip.on(q, q.global_position), 5.0)
	q.tethered(1)
	b.linear_velocity = Vector3(15, 0, 0)
	await ticks(180)
	var slow := INF
	for o in k.living():
		slow = minf(slow, o.linear_velocity.x)
	check(b.linear_velocity.x > 9.0, "A 6 ton block at 15 m/s does not mind the kites (%.0f m/s left)" % b.linear_velocity.x)
	check(slow > 5.0, "Tied to it, the whole chain goes with it (the slowest at %.0f m/s)" % slow)
	check(on_a_leash(q), "And no cable gives")
	await done()


func _tangle() -> void:
	await fly(Vector3(0, 13, -16))
	var before := k.hull01()
	for i in 4:
		# Where that kite will be when the puck gets there.
		var goal: Kites.Kite = k.kites[3]
		look(goal.global_position + goal.linear_velocity * (goal.global_position.distance_to(exo.global_position) / GravityPuck.THROW + 0.05))
		if belt.puck.state == GravityPuck.Is.READY:
			belt.puck.press()
		# Pressed again next to them, it stays hanging there.
		for j in 60:
			await ticks(1)
			if belt.puck.state != GravityPuck.Is.FLY:
				break
			if k.living().any(func(q: Kites.Kite) -> bool: return q.global_position.distance_to(belt.puck.at) < 4.5):
				belt.puck.press()
		if belt.puck.state == GravityPuck.Is.PULL:
			break
		await ticks(140)
	check(belt.puck.state == GravityPuck.Is.PULL, "The puck sticks to a kite, or hangs in the air beside them")
	var knot := false
	var close := INF
	for i in 280:
		await ticks(1)
		if k.dead:
			break
		knot = knot or k.mode == Kites.Doing.TANGLED
		var wide := 0.0
		for q in k.living():
			wide = maxf(wide, q.global_position.distance_to(k.living()[k.living().size() / 2].global_position))
		close = minf(close, wide)
	check(knot, "Pulled into one spot they tangle (all within %.1f m)" % close)
	check(k.dead or k.hull01() < before - 0.15, "And their cables short out on them (%d %% left)" % (0 if k.dead else roundi(k.hull01() * 100.0)))
	await done()


func _resonator() -> void:
	await fly(Vector3(0, 12, -16))
	var q: Kites.Kite = k.kites[3]
	look(q.global_position)
	belt.resonator.press()
	var dead_at := -1
	for i in 330:
		await ticks(1)
		if not q.alive and dead_at < 0:
			dead_at = i
	check(dead_at > 90, "A resonator on one kite shakes it to pieces (after %.1f s)" % (dead_at / 60.0))
	check(k.kites[2].hp < k.kites[0].hp / 1.5 and k.kites[4].hp < k.kites[6].hp, "The cable carries the note on to the others, weaker from kite to kite (%d %d %d | %d %d %d)" % [k.kites[0].hp, k.kites[1].hp, k.kites[2].hp, k.kites[4].hp, k.kites[5].hp, k.kites[6].hp])
	check(k.living().size() >= 4, "One fork alone does not kill the swarm (%d of 7 left)" % k.living().size())
	await done()


func _current() -> void:
	await fly(Vector3(0, 12, -16))
	Elements.shock(k, 30.0, exo)
	var lost: Array[float] = []
	for q in k.kites:
		lost.append(q.max_hp - q.hp)
	check(is_equal_approx(lost[0], 30.0) and is_equal_approx(lost[1], 15.0) and is_equal_approx(lost[2], 7.5) and lost[6] > 0.0, "A current that gets into one runs on down the cable, half as strong with every kite (%s)" % [lost.map(func(p: float) -> String: return "%.1f" % p)])
	check(k.mode == Kites.Doing.SOAR and k.can_act(), "And the swarm still has its wits about it")
	await done()
	# Swung into the force field round the block.
	await fly(Vector3(0, 12, -16))
	var q: Kites.Kite = k.kites[6]
	var f := post(q.global_position + Vector3(0, 0, 7), Vector3(60, 30, 1))
	f.collision_layer = Layers.FIELD
	f.add_to_group(&"field")
	k.hooked(q, exo, &"grapple")
	k.hauled(true)
	for i in 90:
		if not q.alive:
			break
		q.push((Vector3.BACK * 10.0 - q.linear_velocity) * q.mass)
		await ticks(1)
	check(not q.alive, "A kite swung into the force field burns out at once, also at 10 m/s")
	check(k.kites[5].hp < k.kites[5].max_hp * 0.4 and k.kites[2].hp > k.kites[2].max_hp * 0.6, "Its neighbour gets a good share of that, the far end little (%d and %d left)" % [maxf(k.kites[5].hp, 0.0), k.kites[2].hp])
	await done()


## Sends the tail down and steps aside.
func miss() -> Kites.Kite:
	k.attack(Kites.Doing.DART)
	var t := 0
	while k.mode == Kites.Doing.DART and k.step < 2 and t < 560:
		await ticks(1)
		t += 1
	exo.global_position += Vector3(9, 0, 4)
	while k.mode == Kites.Doing.DART and k.step < 3 and t < 700:
		await ticks(1)
		t += 1
	return k._dart


func _dart_and_spike() -> void:
	await fly()
	var q := await miss()
	check(q.stuck > 0.0 and q.freeze, "A dart that misses sticks in the ground")
	var held := true
	var t := 0
	while q.stuck > 0.0 and t < 200:
		await ticks(1)
		t += 1
		held = held and on_a_leash(q)
	check(held, "While it sticks, the chain cannot leave")
	check(k._stitch == 0, "You are far off by then, so no other dives after it")
	check(t > 120 and t < 190, "It sits there for about two and a half seconds (%.1f s)" % (t / 60.0))
	await ticks(180)
	check(q.alive and not q.freeze and q.global_position.y > 3.0, "Left alone it pulls itself out and flies on")
	q = await miss()
	check(q.stuck > 0.0, "It dives again")
	await ticks(100)
	check(not k.is_open(), "The first second and a half of that it stands open, no longer")
	Hit.deal(q, Hit.make(Hit.SPIKE, 260.0, q.global_position, Vector3.DOWN, exo))
	var at := q.global_position
	check(q.pinned and not q.alive, "A rail spike nails it down")
	held = true
	for i in 480:
		await ticks(1)
		held = held and on_a_leash(q)
	check(q.global_position.distance_to(at) < 0.05, "It stays nailed")
	check(held and k.living().size() == 6, "And the others fly on a leash, for good")
	await done()


func _three_dives() -> void:
	await fly()
	k.attack(Kites.Doing.DART)
	var t := 0
	var was := 0
	var aimed := 0
	var seen: Array[int] = []
	var most := 0
	while k.mode == Kites.Doing.DART and t < 1500:
		await ticks(1)
		t += 1
		if k.step != was:
			was = k.step
			match was:
				1:
					aimed = t
				2:
					# A step to the side, no more.
					exo.global_position.x += 2.6 if seen.size() % 2 == 0 else -2.6
				3:
					seen.append(t - aimed)
		var sticks := 0
		for q in k.living():
			sticks += int(q.stuck > 0.0)
		most = maxi(most, sticks)
	check(seen.size() == 3 and exo.hits.is_empty(), "Who only steps aside gets the next one up the cable, and one more: three dives, and all can be dodged (%d, %d hits)" % [seen.size(), exo.hits.size()])
	check(most == 3, "Then all three stick in the ground at once, and that is your moment (%d)" % most)
	check(not seen.is_empty() and seen.min() >= 40, "A red ring shows every one of them, the shortest %.1f s ahead" % ((seen.min() if seen else 0) / 60.0))
	await done()


## A blow of the pile at one of them.
func ram(q: Kites.Kite, points := 140.0) -> Hit:
	var b := Hit.make(Hit.PILE, points, q.global_position, Vector3.DOWN, exo, exo)
	Hit.deal(q, b)
	return b


func _out_of_step() -> void:
	await fly()
	ram(k.kites[3], 20.0)
	near(k.kites[3].hp, Kites.HP - 10.0, 0.1, "In step a quick punch at a kite counts half")
	ram(k.kites[6])
	await ticks(2)
	check(k.living().size() == 6 and not k.is_open(), "A full ram ends the one it hits, no more")
	await done()
	# A dive that misses.
	await fly()
	k.attack(Kites.Doing.DART)
	var t := 0
	while k.mode == Kites.Doing.DART and k.step < 2 and t < 560:
		await ticks(1)
		t += 1
	exo.global_position += Vector3(9, 0, 4)
	while k.mode == Kites.Doing.DART and k.step < 3 and t < 700:
		await ticks(1)
		t += 1
	var q := k._dart
	check(k.is_open() and k.open_why == &"down" and q.stuck > 0.0, "A dive that sticks in the street throws them out of step")
	var place := q.place
	var blow := ram(q)
	await ticks(2)
	var gone: Array[int] = []
	for i in 7:
		if not k.kites[i].alive:
			gone.append(i)
	check(blow.in_opening and gone.size() >= 2 and gone.has(place), "A full ram in that moment runs on down the cable: %d kites gone (%s, hit was %d)" % [gone.size(), gone, place])
	check(not k.is_open(), "One blow for one opening")
	await done()
	# In a knot.
	await fly()
	for o in k.living():
		o.global_position = k.center() + Vector3(o.place % 3 - 1, o.place / 3.0 - 1, (o.place * 2) % 3 - 1) * 1.4
		o.linear_velocity = Vector3.ZERO
	placing = true
	k._swung = 2.0
	await ticks(20)
	check(k.mode == Kites.Doing.TANGLED and k.is_open() and k.open_why == &"tied", "Tangled up they stand open")
	ram(k.kites[3])
	await ticks(2)
	check(k.living().size() <= 4, "And one heavy blow into the knot ends three of them (%d left)" % k.living().size())
	placing = false
	await done()
	# Out of the player's hands.
	await fly(Vector3(0, 12, -16))
	k.hooked(k.kites[4], exo, &"grapple")
	k.hauled(true)
	check(k.is_open(), "One of them caught, the others are out of step")
	await ticks(150)
	k.unhooked(k.kites[4], exo, &"grapple")
	k.hauled(false)
	check(k.is_open() and k.open_left > 1.0, "And once more when it is let go")
	await done()


func _plate() -> void:
	await fly()
	var s := Shielded.new()
	y.add_child(s)
	s.global_position = exo.global_position + Vector3(0, 0, 3)
	k.set_target(s)
	k.attack(Kites.Doing.TRAWL)
	var t := 0
	while s.hits.is_empty() and t < 700:
		await ticks(1)
		t += 1
	await ticks(2)
	var hurt := 0
	var limp := 0
	for q in k.living():
		hurt += int(q.hp <= q.max_hp - 24.0)
		limp += int(q.daze > 1.0)
	check(not s.hits.is_empty() and hurt == 7, "Taken on the Rebound Plate, the jolt runs back through all seven (%d hurt)" % hurt)
	check(limp == 7, "And they hang limp for a moment")
	check(k.cables[0].heat < 0.2, "The cables go cold")
	check(k.is_open() and k.open_why == &"guard", "That is an opening")
	await done()


## How far the line of kites still has to go to the player.
func _line_away() -> float:
	var near_ := INF
	for c in k.cables:
		if c:
			var at: Vector3 = c.closest(exo.global_position, exo.global_position + Vector3.UP * 6.0).at
			near_ = minf(near_, Vector2(at.x - exo.global_position.x, at.z - exo.global_position.z).length())
	return near_


func _trawl() -> void:
	await fly()
	k.attack(Kites.Doing.TRAWL)
	await ticks(60)
	while k.mode == Kites.Doing.TRAWL:
		await ticks(1)
	check(exo.hits.size() > 0 and exo.hits[0].kind == Hit.SHOCK, "Whoever stands still is caught by the trawl")
	near(exo.hits[0].amount if exo.hits else 0.0, Kites.TOUCH, 0.1, "A hot cable costs 14 points")
	exo.hits.clear()
	exo.velocity = Vector3.ZERO
	await ticks(120)
	k.attack(Kites.Doing.TRAWL)
	var red := -1
	var glows := INF
	var t := 0
	var jumps := 0
	var was := 0
	var ways: Array[Vector3] = []
	while k.mode == Kites.Doing.TRAWL:
		await ticks(1)
		t += 1
		if k.step != was:
			was = k.step
			if was == 2:
				red = -1
				ways.append(k._line_dir)
		if red < 0 and was >= 2 and k.cables[2].heat > 0.3:
			red = t
		if was == 3 and jumps < ways.size() and _line_away() < Kites.LINE_SPEED * 0.62:
			jumps += 1
			exo.velocity.y = sqrt(2.0 * 12.0 * 3.0)
			glows = minf(glows, (t - red) / 60.0)
	check(ways.size() == 2 and ways[0].dot(ways[1]) < -0.99, "The line turns round behind you and comes back, once (%d times over you)" % ways.size())
	check(jumps == 2 and exo.hits.is_empty(), "A jump of 3 m at the right moment clears it, both times (%d jumps, %d hits)" % [jumps, exo.hits.size()])
	check(glows > 0.9, "Each time the cables glow for a second and a half before the line arrives (%.1f s until you have to jump)" % glows)
	await done()
	# Gone when it turns round.
	await fly()
	k.attack(Kites.Doing.TRAWL)
	was = 0
	var passes := 0
	while k.mode == Kites.Doing.TRAWL:
		await ticks(1)
		if k.step != was:
			was = k.step
			passes += int(was == 3)
			if was == 4:
				exo.global_position += k._line_dir.cross(Vector3.UP) * 34.0
	check(passes == 1, "Nobody there any more, it does not come back (%d)" % passes)
	await done()


func _ring() -> void:
	await fly()
	k.attack(Kites.Doing.RING)
	var t := 0
	var hot := 0
	var wide := 0.0
	while k.mode == Kites.Doing.RING and k.step < 2 and t < 600:
		await ticks(1)
		t += 1
	while k.mode == Kites.Doing.RING and k.step == 2 and exo.hits.is_empty() and t < 900:
		await ticks(1)
		t += 1
		hot += 1
		if hot == 20:
			for q in k.living():
				wide = maxf(wide, Vector2(q.global_position.x - exo.global_position.x, q.global_position.z - exo.global_position.z).length())
	check(wide > 6.0 and wide < 13.0, "They circle the player about 9 m out (%.1f m)" % wide)
	check(hot > 70, "From the first glow it takes more than a second until the ring can hurt (%.1f s)" % (hot / 60.0))
	while k.mode == Kites.Doing.RING and t < 1200:
		await ticks(1)
		t += 1
	check(exo.hits.size() > 0, "Whoever stays inside is burnt")
	await done()


func _corner() -> void:
	await set_up()
	post(Vector3(4, 10, 4), Vector3(8, 20, 8))
	var a := box(Vector3(-3, 6, -3), Vector3(0.6, 0.6, 0.6), 80.0)
	var b := box(Vector3(4, 6, -3), Vector3(0.6, 0.6, 0.6), 80.0)
	for x: RigidBody3D in [a, b]:
		x.gravity_scale = 0.0
		x.linear_damp = 1.0
	var c := AirCable.link(a, b, 9.0)
	await ticks(5)
	check(c.bends.is_empty(), "A cable with nothing in its way is straight")
	for i in 240:
		a.apply_central_force(Vector3(-40, 0, 420))
		b.apply_central_force(Vector3(420, 0, -40))
		await ticks(1)
	var clear := true
	var p := c.path()
	for i in p.size() - 1:
		clear = clear and Phys.ray(self, p[i].lerp(p[i + 1], 0.02), p[i].lerp(p[i + 1], 0.98), Layers.WORLD).is_empty()
	check(c.bends.size() >= 1 and clear, "Dragged round the corner of a building it bends there and does not cut through (%d bends)" % c.bends.size())
	near(c.bends[0].x if c.bends else 99.0, 0.0, 0.3, "It lies on the corner")
	check(c.span() < 9.0 * 1.08, "Bent, it is as long as before (%.2f m of 9)" % c.span())
	for i in 200:
		a.apply_central_force(Vector3(-200, 0, -600))
		await ticks(1)
	check(c.bends.is_empty(), "Pulled back, it comes off the corner again")
	await done()


## Something that breaks, and remembers by what.
class Weak extends StaticBody3D:
	var hp := 100.0
	var by: Array[StringName] = []
	func take_hit(hit: Hit) -> float:
		by.append(hit.kind)
		hp -= hit.amount
		if hp <= 0.0:
			queue_free()
		return hit.amount


func weak(at: Vector3, size: Vector3, hp: float) -> Weak:
	var b := Weak.new()
	b.hp = hp
	b.collision_layer = Layers.WORLD
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	y.add_child(b)
	b.global_position = at
	return b


## Lays the fourth cable round the corner of a post that stands at (0, 8, -20) and is 1 m thick, and
## holds both ends there with the cable pulled straight.
func round_the_post() -> AirCable:
	var c: AirCable = k.cables[3]
	var a: Kites.Kite = c.a
	var b: Kites.Kite = c.b
	for q in [a, b]:
		q.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		q.freeze = true
	var hold := func(q: Kites.Kite, end: Vector3, own: Vector3) -> void:
		q.global_transform = Transform3D(Basis.IDENTITY, end - own * q.grown)
	var edge := Vector3(0.5, 8.0, -20.5)
	var first := Vector3(-3.0, 8.0, -21.2)
	var rest := c.length - first.distance_to(edge) - 0.05
	placing = true
	for i in 60:
		var way := Vector3(1.0, 0.0, -0.2).normalized().slerp(Vector3(0.75, 0.0, 0.66).normalized(), i / 59.0)
		hold.call(a, first, Kites.TAIL)
		hold.call(b, edge + way * rest, Kites.NOSE)
		if i == 0:
			c.bends.clear()
		await ticks(1)
	await ticks(20)
	placing = false
	return c


func _saws_free() -> void:
	# A post that breaks.
	await fly(Vector3(0, 14, -34), 30)
	var p := weak(Vector3(0, 8, -20), Vector3(1, 16, 1), 100.0)
	var c: AirCable = await round_the_post()
	check(c.bends.size() > 0 and c.heat < 0.3, "A cable lies round a post and pulls (%d bends)" % c.bends.size())
	var t := 0
	var red := 0
	while is_instance_valid(p) and t < 600:
		await ticks(1)
		t += 1
		if red == 0 and c.heat > 0.6:
			red = t
	check(not is_instance_valid(p) and red > 20 and t - red > 10, "After two seconds it is red hot, and then it saws the post in two (red after %.1f s, through after %.1f s)" % [red / 60.0, t / 60.0])
	await ticks(60)
	check(c.bends.is_empty() and c.heat < 0.5, "Free again, it cools down")
	await done()
	# One that does not.
	await fly(Vector3(0, 14, -34), 30)
	post(Vector3(0, 8, -20), Vector3(1, 16, 1))
	c = await round_the_post()
	t = 0
	while not c.bends.is_empty() and t < 900:
		await ticks(1)
		t += 1
	check(c.bends.is_empty(), "What it cannot saw through it slips off (after %.1f s)" % (t / 60.0))
	await done()


func _shut_in() -> void:
	await fly(Vector3(0, 6, -30), 1)
	post(Vector3(0, 12.5, -30), Vector3(26, 1, 22))
	post(Vector3(0, 6, -41.5), Vector3(26, 12, 1))
	post(Vector3(-13.5, 6, -30), Vector3(1, 12, 24))
	post(Vector3(13.5, 6, -30), Vector3(1, 12, 24))
	var panes: Array[Weak] = []
	for i in 4:
		panes.append(weak(Vector3(-9.75 + 6.5 * i, 6, -18.5), Vector3(6.5, 12, 0.4), 40.0))
	var t := 0
	while t < 1500 and k.living().any(func(q: Kites.Kite) -> bool: return q.global_position.z < -18.0 and q.global_position.y < 12.0):
		await ticks(1)
		t += 1
	var broken := panes.filter(func(w: Variant) -> bool: return not is_instance_valid(w)).size()
	check(t < 1500 and broken > 0, "Shut in, they beat a way out through the windows (%d of 4 broken, all out after %.0f s)" % [broken, t / 60.0])
	check(k.living().size() == 7, "And lose nobody over it (%d left)" % k.living().size())
	await done()


func _last_two() -> void:
	await fly()
	var gone := [0]
	k.died.connect(func(_h: Hit) -> void: gone[0] += 1)
	for i: int in [6, 5, 4, 3, 2]:
		if k.kites[i].alive:
			kill(k.kites[i])
		await ticks(3)
	check(k.living().size() == 2 and k.mode == Kites.Doing.LOOSE, "The last two cut themselves loose")
	check(k.cables.all(func(c: Variant) -> bool: return c == null or not is_instance_valid(c) or c.is_queued_for_deletion() or not c.a.alive and not c.b.alive), "No cable holds them any more")
	k.peaceful = false
	var hit := false
	for i in 900:
		await ticks(1)
		if exo.hits.size() > 0:
			hit = true
			break
	check(hit, "Alone they dive at the player one after the other")
	for q: Kites.Kite in k.living().duplicate():
		kill(q)
	check(k.dead and gone[0] == 1 and k.hull01() <= 0.0, "With the last kite the swarm is dead, once")
	check(not k.is_in_group(&"robots"), "And is no robot any more")
	await done()
	# Under a roof, with a wall on three sides.
	await fly(Vector3(0, 14, -18), 10)
	post(Vector3(0, 5.5, 0), Vector3(16, 1, 16))
	post(Vector3(0, 2.5, -7.5), Vector3(16, 5, 1))
	post(Vector3(-7.5, 2.5, 0), Vector3(1, 5, 16))
	post(Vector3(7.5, 2.5, 0), Vector3(1, 5, 16))
	for i: int in [6, 5, 4, 3, 2, 1]:
		if k.kites[i].alive:
			kill(k.kites[i])
		await ticks(3)
	k.peaceful = false
	var until := 0
	while until < 900 and k.step != 2 and not k.dead:
		await ticks(1)
		until += 1
	check(k.living().size() == 1 and k.step == 2, "The last one finds the open side of the shelter you hide in, and dives (after %.0f s)" % (until / 60.0))
	await done()
	# With nobody to be seen at all.
	await fly(Vector3(0, 14, -18), 10)
	for i: int in [6, 5, 4, 3, 2]:
		if k.kites[i].alive:
			kill(k.kites[i])
		await ticks(3)
	until = 0
	while until < 2400 and not k.dead:
		await ticks(1)
		until += 1
	near(until / 60.0, Kites.ALONE, 5.0, "Without the cable they do not last: the last two drop out of the air by themselves")
	await done()
	# Whatever ends the swarm itself.
	await fly()
	k.die(Hit.make(Hit.BLAST, 10.0, k.center(), Vector3.UP))
	await ticks(150)
	var up := 0
	for q in k.kites:
		if q.alive or not q.loose or q.global_position.y > 3.0:
			up += 1
	check(up == 0 and k.living().is_empty(), "Ended all at once, nothing is left flying (%d)" % up)
	await done()


func _round_the_block() -> void:
	await fly(Vector3(0, 16, 8), 0, true)
	var before := Clock.new()
	var after := Clock.new()
	y.add_child(before)
	y.add_child(after)
	y.move_child(before, k.get_index())
	var costs := PackedFloat32Array()
	var ropes := PackedFloat32Array()
	var way := 0.0
	var was := k.global_position
	for i in 2400:
		# The player runs through the streets.
		var a := i * 0.004
		exo.global_position = Vector3(sin(a) * 40.0, exo.global_position.y, 0.0) if int(a / TAU) % 2 == 0 else Vector3(0.0, exo.global_position.y, sin(a) * 40.0)
		await ticks(1)
		way += k.global_position.distance_to(was)
		was = k.global_position
		if i > 60:
			costs.append(after.at - before.at + AirCable._solver.cost)
			ropes.append(AirCable._solver.cost)
	costs.sort()
	ropes.sort()
	var each := costs[costs.size() / 2]
	var rope := ropes[ropes.size() / 2]
	check(k.living().size() == 7 and k.brushes <= 12, "They fly round the block for 40 s and only brush it now and then (%d times, %d alive)" % [k.brushes, k.living().size()])
	check(way > 300.0, "They keep moving (%.0f m)" % way)
	check(each < 600.0, "All seven with their cables cost less than 0.6 ms a tick (%.2f ms, of it cables %.2f; one tick in a hundred %.2f)" % [each / 1000.0, rope / 1000.0, costs[int(costs.size() * 0.99)] / 1000.0])
	await done()
