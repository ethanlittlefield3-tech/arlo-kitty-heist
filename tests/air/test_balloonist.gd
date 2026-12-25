extends AirCase
## The Balloonist, one rule after the other. `-- --rule=hole` runs the ones with that in their name.

var _who: Node3D


func run() -> void:
	var only := str(Game.args.get("rule", ""))
	for m in get_method_list():
		var n: String = m.name
		if n.begins_with("rule_") and (only == "" or n.contains(only)):
			field(BLOCKS)
			_who = Game.exo
			await ticks(3)
			await call(n)
			_clear()
			await ticks(3)


func _clear() -> void:
	Input.action_release(&"palm")
	for c in get_children():
		c.queue_free()


func _one(at := Vector3(0, 20, 0), hunts := true) -> Balloonist:
	var r := put(&"balloonist", at) as Balloonist
	r.set_target(_who if hunts else null)
	return r


func _off(b: Variant) -> bool:
	return not is_instance_valid(b) or b.state == AirBomb.State.GONE


func rule_holds_its_height() -> void:
	var r := _one(Vector3(0, 20, 0), false)
	var low := INF
	var high := -INF
	var tilt := 1.0
	for i in 60 * 30:
		await ticks(1)
		low = minf(low, r.core.global_position.y)
		high = maxf(high, r.core.global_position.y)
		tilt = minf(tilt, r.bag.global_basis.y.y)
	check(low > 18.5 and high < 21.5, "left alone, it holds its height within 1.5 m for 30 s (%.2f to %.2f of 20)" % [low, high])
	check(tilt > 0.94, "and it floats upright (%.2f)" % tilt)


func rule_bombs_land_in_their_rings() -> void:
	var r := _one(Vector3(6, 20, 8))
	var worst := {"off": 0.0, "n": 0, "went": 0}
	r.dropped.connect(func(b: AirBomb, spot: Vector3) -> void:
		worst.n += 1
		b.went_off.connect(func(at: Vector3) -> void:
			worst.went += 1
			worst.off = maxf(worst.off, Vector2(at.x - spot.x, at.z - spot.z).length())))
	_who.set(&"hull", 1e6)
	await ticks(60 * 24)
	check(worst.n >= 4, "it drops a bomb about every 4.5 s (%d in 24 s)" % worst.n)
	check(worst.went >= worst.n - 1 and worst.off < 1.5, "every bomb goes off inside its ring, within 1.5 m of the middle (%.2f)" % worst.off)
	var hits: Array = _who.get(&"hits")
	check(hits.size() > 0, "someone who stands still in the ring is hurt (%d times)" % hits.size())
	check(r.bomb_count() >= 2, "it makes new bombs (%d on the rack)" % r.bomb_count())


func rule_it_throws_at_a_roof() -> void:
	var r := _one(Vector3(0, 20, 0))
	_wall(Vector3(0, 9, 25), Vector3(10, 18, 10))
	_who.global_position = Vector3(0, 18.1, 25)
	_who.set(&"hull", 1e6)
	var worst := {"off": 0.0, "n": 0, "lob": 0}
	r.dropped.connect(func(b: AirBomb, spot: Vector3) -> void:
		worst.lob += 1 if r._lob else 0
		b.went_off.connect(func(at: Vector3) -> void:
			worst.n += 1
			worst.off = maxf(worst.off, Vector2(at.x - spot.x, at.z - spot.z).length())))
	await ticks(60 * 14)
	check(worst.lob >= 1, "someone on a roof as high as it is gets a bomb thrown at them (%d in 14 s)" % worst.lob)
	check(worst.n >= 2 and worst.off < 1.5, "and that lands in its ring too (%.2f m off at most)" % worst.off)
	check(r.core.global_position.y > 34.0, "until it has climbed over them (%.0f m, the roof is at 18)" % r.core.global_position.y)


func rule_a_runner_is_not_hit_in_the_middle() -> void:
	var r := _one(Vector3(0, 20, -60))
	_who.global_position = Vector3(0, 0.1, -80)
	_who.set(&"hull", 1e6)
	var n := {"n": 0}
	r.dropped.connect(func(_b: AirBomb, _s: Vector3) -> void: n.n += 1)
	var way := 1.0
	for i in 60 * 40:
		if _who.global_position.z * way > 85.0:
			way = -way
		_who.velocity = Vector3(0, _who.velocity.y, 9.0 * way)
		await ticks(1)
	var worst := 0.0
	for h: Hit in _who.get(&"hits"):
		worst = maxf(worst, h.amount)
	check(n.n >= 2, "someone who runs at 9 m/s still gets bombs thrown at them (%d in 40 s)" % n.n)
	check(worst < 24.0, "someone who keeps running at 9 m/s is never hit in the middle (worst %.0f of 35)" % worst)


func rule_a_bomb_hurts_other_robots() -> void:
	var r := _one(Vector3(3, 20, 3))
	var other := Game.spawn(&"nobody", Vector3(2.0, 0.2, 0))
	_who.set(&"hull", 1e6)
	var before: float = other.call(&"hull01") if other.has_method(&"hull01") else 1.0
	await until(func() -> bool: return not is_instance_valid(other) or other.get(&"dead") == true or other.call(&"hull01") < before, 14.0)
	check(not is_instance_valid(other) or other.get(&"dead") == true or other.call(&"hull01") < before - 0.1, "a robot that stands in the ring is hurt by the bomb")
	check(not r.dead, "and the Balloonist is not")


func rule_a_block_into_the_rack() -> void:
	var r := _one(Vector3(0, 20, 0), false)
	await ticks(60)
	var at := r.core.global_transform * Vector3(0, -2.2, -0.9)
	var from := at + Vector3(0, -3.0, -12.0)
	var b := throw(200.0, from, at, 20.0)
	var t := from.distance_to(at) / 19.0
	b.linear_velocity = (at + r.core.linear_velocity * t - from) / t + Vector3.UP * 6.0 * t
	await until(func() -> bool: return r.bomb_count() == 0, 3.0)
	await ticks(30)
	check(r.bomb_count() == 0 and not r.dead and r.hull01() < 0.6 and r.hull01() > 0.5 and r.is_open(), "a 200 kg block at 20 m/s into the bomb rack sets it off: four tenths of its hull are gone, and it reels (%.2f left)" % r.hull01())
	await ticks(60 * 12)
	check(not r.dead and r.bomb_count() >= 2 and r.core.global_position.y < 40.0, "it does not fly off without its bombs, and makes new ones (%d, %.0f m up)" % [r.bomb_count(), r.core.global_position.y])
	r.bombs[r._best_bomb()].set_off(0.0, _who)
	await ticks(20)
	check(not is_instance_valid(r) or r.dead, "the second time ends it")


func rule_one_hole() -> void:
	var r := _one()
	await ticks(60)
	Hit.deal(r.bag, Hit.make(Hit.PILE, 100.0, r.bag.global_transform * Vector3(2.9, 0.5, 0), Vector3.LEFT, _who))
	check(r.holes.size() == 1, "one good blow of the pile makes a hole")
	var from := r.core.global_position.y
	var low := from
	for i in 60 * 9:
		await ticks(1)
		low = minf(low, r.core.global_position.y)
	check(r.holes.is_empty() and not r.dead and from - low > 4.0, "one hole lets it down into reach, and then it is patched (from %.0f m to %.0f)" % [from, low])
	await ticks(60 * 8)
	check(r.core.global_position.y > 13.0, "and it is up there again (%.0f m)" % r.core.global_position.y)


func rule_two_holes() -> void:
	var r := _one()
	await ticks(60)
	Hit.deal(r.bag, Hit.make(Hit.PILE, 100.0, r.bag.global_transform * Vector3(2.9, 0.5, 0), Vector3.LEFT, _who))
	await ticks(120)
	Hit.deal(r.bag, Hit.make(Hit.PILE, 100.0, r.bag.global_transform * Vector3(-2.9, 0.5, 0), Vector3.RIGHT, _who))
	check(r.holes.size() == 2, "a second blow before that makes a second hole")
	var t := 0.0
	while t < 20.0 and is_instance_valid(r) and not r.dead and r.core.global_position.y > 3.4:
		await ticks(6)
		t += 0.1
	check(t > 2.0 and t < 12.0, "two holes bring it down to the street (%.1f s)" % t)
	await until(func() -> bool: return r.bomb_count() == 0, 4.0)
	await ticks(10)
	check(r.bomb_count() == 0 and r.is_open() and not r.dead and r.hull01() > 0.45, "there its bombs go off, and it lies open (%.2f left)" % r.hull01())
	await until(func() -> bool: return r.holes.is_empty(), 5.0)
	var up := await until(func() -> bool: return r.core.global_position.y > 12.0, 14.0)
	check(r.holes.is_empty() and up and not r.dead, "then it is patched and goes up again (%.0f m)" % r.core.global_position.y)


func rule_nearly_done_it_stays_down() -> void:
	var r := _one(Vector3(0, 14, 0))
	await ticks(60)
	r.hull = r.max_hull * 0.44
	for x: float in [2.9, -2.9]:
		Hit.deal(r.bag, Hit.make(Hit.TEAR, 9.0, r.bag.global_transform * Vector3(x, 0.5, 0), Vector3(-x, 0, 0).normalized(), _who))
		await ticks(12)
	await until(func() -> bool: return not is_instance_valid(r) or r.dead, 16.0)
	check(not is_instance_valid(r) or r.dead, "with less than half of its hull left it does not get up again")


## Under it when it comes down with a full rack.
func rule_a_full_rack_is_one_blow() -> void:
	var r := _one(Vector3(0, 20, 0), false)
	await ticks(30)
	for i in 4:
		r.bombs[i].set_off(0.05 + 0.07 * i)
	_who.global_position = r.core.global_position + Vector3(0, -3.6, 0)
	await until(func() -> bool: return r.bomb_count() == 0, 2.0)
	await ticks(5)
	var sum := 0.0
	for h: Hit in _who.get(&"hits"):
		sum += h.amount
	check(sum > 15.0 and sum < 62.0, "a rack of four that goes off beside you is one big blow, not four (%.0f points)" % sum)


func rule_a_caught_bomb_opens_it() -> void:
	var r := _one()
	await until(func() -> bool: return r.mode == Balloonist.Mode.AFTER, 8.0)
	var falling := get_tree().get_nodes_in_group(&"catchable").filter(func(n: Node) -> bool: return n is AirBomb and n.state == AirBomb.State.AIR)
	_who.add_to_group(&"player")
	if falling.size() > 0:
		falling[0].caught(_who)
	check(falling.size() > 0 and r.is_open(), "a bomb caught on its way down throws it out of step")
	_who.remove_from_group(&"player")


func rule_three_holes() -> void:
	var r := _one()
	await ticks(60)
	for at: Vector3 in [Vector3(2.9, 0.5, -1.0), Vector3(-2.2, 1.8, 0.5), Vector3(1.0, 0.2, 4.3)]:
		Hit.deal(r.bag, Hit.make(Hit.PILE, 100.0, r.bag.global_transform * at, -at.normalized(), _who))
		await ticks(12)
	var t := 0.0
	var fast := 0.0
	while t < 20.0 and not r.dead and r.core.global_position.y > 3.4:
		await ticks(6)
		t += 0.1
		fast = maxf(fast, maxf(r.bag.linear_velocity.length(), r.bag.angular_velocity.length() * 3.0))
	check(t < 8.0, "three holes: it is down within 8 s (%.1f)" % t)
	check(fast > 6.0, "and whirls about on the way (%.1f m/s)" % fast)


func rule_all_bombs_cut() -> void:
	var r := _one()
	await ticks(60)
	for i in 4:
		if r.bombs[i]:
			Hit.deal(r.bombs[i], Hit.make(Hit.SPIKE, 120.0, r.bombs[i].global_position, Vector3.DOWN, _who))
	await ticks(3)
	check(r.bomb_count() == 0 and r.runaway, "a spike opens the clamp, and with four bombs gone it can not hold itself down")
	var high := 0.0
	var t := 0.0
	while t < 25.0 and not r.dead and r.holes.is_empty():
		high = maxf(high, r.core.global_position.y)
		await ticks(6)
		t += 0.1
	check(r.holes.size() == 1 and high > 42.0, "it shoots up until the field tears its bag (%.0f m after %.1f s)" % [high, t])
	var down := await until(func() -> bool: return r.core.global_position.y < 4.0, 12.0)
	await ticks(20)
	check(down and not r.dead and r.is_open() and r.hull01() < 0.9 and r.hull01() > 0.6, "from up there it comes down hard, and lies open (%.2f left)" % r.hull01())
	var up := await until(func() -> bool: return r.core.global_position.y > 12.0, 16.0)
	check(up and not r.runaway and not r.dead, "but it gets up once more (%.0f m)" % r.core.global_position.y)


func rule_nearly_done_the_field_ends_it() -> void:
	var r := _one(Vector3(0, 60, 0))
	await ticks(60)
	r.hull = r.max_hull * 0.3
	for i in 4:
		if r.bombs[i]:
			Hit.deal(r.bombs[i], Hit.make(Hit.SPIKE, 120.0, r.bombs[i].global_position, Vector3.DOWN, _who))
	await until(func() -> bool: return not is_instance_valid(r) or r.dead, 12.0)
	check(not is_instance_valid(r) or r.dead, "with a third of its hull or less it bursts on the field")


func rule_two_bombs_cut() -> void:
	var r := _one(Vector3(0, 20, 0), false)
	await ticks(60)
	var from := r.core.global_position.y
	for i in 2:
		Hit.deal(r.bombs[i], Hit.make(Hit.SPIKE, 120.0, r.bombs[i].global_position, Vector3.DOWN, _who))
	var high := from
	for i in 60 * 6:
		await ticks(1)
		high = maxf(high, r.core.global_position.y)
	check(high > from + 1.2, "with two bombs gone it bobs up (%.1f m)" % (high - from))
	await ticks(60 * 14)
	check(absf(r.core.global_position.y - 20.0) < 3.0 and not r.dead, "and finds its height again (%.1f)" % r.core.global_position.y)


func rule_a_bomb_thrown_back() -> void:
	var r := _one()
	await ticks(60)
	var b := AirBomb.put(Transform3D(Basis.IDENTITY, Vector3(0, 2.5, -14.0)))
	b.caught(_who)
	await ticks(60 * 6)
	check(is_instance_valid(b) and b.state == AirBomb.State.HELD, "a bomb in the palm does not go off")
	var to := r.core.global_position - b.global_position
	var t := to.length() / 32.0
	b.thrown(_who, (to + r.core.linear_velocity * t) / t + Vector3.UP * 6.0 * t)
	var went := {"off": false}
	b.went_off.connect(func(_at: Vector3) -> void: went.off = true)
	await until(func() -> bool: return went.off, 3.0)
	await ticks(30)
	check(went.off and not r.dead and r.hull01() < 0.6 and r.bomb_count() <= 2, "a bomb thrown back at it takes half its hull and its bombs (%.0f of 240, %d bombs left)" % [r.hull, r.bomb_count()])


func _belt() -> GadgetBelt:
	var belt: GadgetBelt = (load("res://gadgets/belt.tscn") as PackedScene).instantiate()
	_who.add_child(belt)
	return belt


func _held(belt: GadgetBelt) -> AirBomb:
	for h in belt.palm.held:
		if h.body is AirBomb:
			return h.body
	return null


func rule_the_palm_robs_the_rack() -> void:
	var r := _one(Vector3(0, 12, -9), false)
	var belt := _belt()
	await ticks(60)
	_look(r.bombs[0].global_position)
	Input.action_press(&"palm")
	await ticks(60)
	check(r.bomb_count() == 4, "in step it holds on to its bombs: the palm gets none off the rack (%d left)" % r.bomb_count())
	r.open_up(2.0, &"trip")
	await until(func() -> bool: return _held(belt) != null and _held(belt).state == AirBomb.State.HELD, 2.0)
	var b := _held(belt)
	check(b != null and r.bomb_count() < 4, "thrown out of step, the palm pulls the bomb you look at off the rack (%d left)" % r.bomb_count())
	_look(Vector3(0, 3, 40))
	await ticks(60 * 5)
	check(is_instance_valid(b) and b.state == AirBomb.State.HELD, "it is quiet in the palm")
	_look(r.core.global_position + r.core.linear_velocity * 0.3)
	await ticks(10)
	_look(r.core.global_position + r.core.linear_velocity * 0.3)
	Input.action_release(&"palm")
	await ticks(60)
	check(not is_instance_valid(r) or r.dead or r.hull01() < 0.6, "and thrown back it does what a bomb does")


func rule_the_palm_catches_what_it_drops() -> void:
	var r := _one(Vector3(0, 20, 0))
	var belt := _belt()
	var caught := {"n": 0}
	belt.palm.caught.connect(func(body: Node3D) -> void: caught.n += 1 if body is AirBomb else 0)
	r.dropped.connect(func(b: AirBomb, _s: Vector3) -> void:
		_look(b.global_position)
		Input.action_press(&"palm"))
	await until(func() -> bool: return caught.n > 0, 9.0)
	await ticks(60)
	var b := _held(belt)
	check(b != null and (_who.get(&"hits") as Array).is_empty(), "a bomb on its way down is caught out of the air, and nobody is hurt")
	# The exo goes down with the bomb in its hand.
	_who.set(&"input_on", false)
	await ticks(4)
	check(is_instance_valid(b) and b.state == AirBomb.State.AIR, "a bomb that falls out of the hand is live again")
	await ticks(60 * 5)
	check(_off(b), "and goes off")
	Input.action_release(&"palm")


func rule_a_pull_lands_it() -> void:
	var r := _one(Vector3(0, 20, 0), false)
	await ticks(60)
	var t := 0.0
	while t < 14.0 and r.core.global_position.y > 3.3 and not r.dead:
		Phys.pull(r.core, Vector3.DOWN * 6000.0, r.core.global_position, 1.0 / 60.0)
		await ticks(1)
		t += 1.0 / 60.0
	check(t < 12.0 and not r.dead, "a pull of 6 kN brings it down to the street (%.1f s)" % t)


func rule_the_exo_on_its_bag() -> void:
	var r := _one(Vector3(0, 24, 0), false)
	await ticks(60)
	var from := 0.0
	for i in 60 * 5:
		Phys.pull(r.bag, Vector3.DOWN * 450.0 * 12.0, r.bag.global_transform * Vector3(0, 2.8, 0.5), 1.0 / 60.0)
		if i == 120:
			from = r.core.global_position.y
		await ticks(1)
	var rate := (from - r.core.global_position.y) / 3.0
	check(rate > 1.6 and rate < 3.4, "with the exo's 450 kg on it, it sinks at 2 to 3 m/s (%.2f)" % rate)


## The real exo in the place of the yard's stand-in. `do` gets its input every tick.
func _real_exo(at: Vector3, do := Callable()) -> Exo:
	_who.free()
	var exo: Exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	exo.position = at
	exo.brain = func(i: ExoInput, _dt: float) -> void:
		i.clear()
		if do.is_valid():
			do.call(i)
	get_child(0).add_child(exo)
	_who = exo
	return exo


func rule_ride_it_down() -> void:
	var press := {"pile": false}
	var exo := _real_exo(Vector3(0, 30.5, 0.5), func(i: ExoInput) -> void: i.pile = press.pile)
	exo.eye.pitch = -1.2
	var r := _one(Vector3(0, 20, 0))
	var from := 0.0
	var on := 0
	for i in 60 * 5:
		await ticks(1)
		if i == 60:
			from = r.core.global_position.y
		on += 1 if exo.on_foot else 0
	var rate := (from - r.core.global_position.y) / 4.0
	check(on > 200, "the exo can land on the bag and stand there (%d of 300 ticks)" % on)
	check(rate > 1.2 and rate < 4.0, "and it sinks under the weight (%.1f m/s)" % rate)
	press.pile = true
	await ticks(50)
	press.pile = false
	await ticks(40)
	check(r.holes.size() == 1 and not r.dead, "the pile goes through the cloth under its feet (hull %.0f of 240)" % r.hull)
	await until(func() -> bool: return not is_instance_valid(r) or r.dead or r.core.global_position.y < 3.0, 12.0)
	check(exo.alive and exo.hull > 60.0, "and it lands with the exo on top, who is fine (hull %.0f)" % exo.hull)


func rule_soft_bombs_have_a_fuse() -> void:
	var b := AirBomb.put(Transform3D(Basis.IDENTITY, Vector3(30, 1.0, 0)))
	b.let_go(Vector3.ZERO)
	await ticks(60 * 2)
	check(is_instance_valid(b) and b.state == AirBomb.State.LYING and b.is_in_group(&"loose"), "a bomb that lands softly lies there and blinks, a loose thing like any other")
	var c := AirBomb.put(Transform3D(Basis.IDENTITY, Vector3(33, 0.6, 0)))
	c.let_go(Vector3.ZERO)
	await ticks(60 * 3)
	check(_off(b), "after 4 s it goes off")
	check(_off(c), "and takes the bomb beside it along")


func rule_one_heavy_blow_is_not_the_end() -> void:
	for where: StringName in [&"cab", &"bag"]:
		var r := _one(Vector3(0, 20, 0), false)
		await ticks(60)
		r.open_up(2.0, &"jam")
		var p: RobotPart = r.part(where)
		Hit.deal(p, Hit.make(Hit.PILE, 200.0, p.global_transform * p.center_of_mass, Vector3.FORWARD, Game.exo, Game.exo))
		check(not r.dead and r.hull01() > 0.4 and r.hull01() < 0.75, "a full ram in an opening, into the %s: it takes a good part of it, not all (%.2f left)" % [where, r.hull01()])
		await ticks(5)


func rule_valves_are_weak() -> void:
	var r := _one(Vector3(0, 20, 0), false)
	await ticks(30)
	Hit.deal(r.bag, Hit.make(Hit.PILE, 100.0, r.bag.global_transform * Vector3(2.9, 0.4, -0.5), Vector3.LEFT, _who))
	var cloth := 240.0 - r.hull
	var h := r.hull
	await ticks(30)
	var valve: Vector3 = r.weak_points()[0]
	Hit.deal(r.bag, Hit.make(Hit.PILE, 100.0, valve, Vector3.DOWN, _who))
	check(h - r.hull > cloth * 3.0 and h - r.hull > 45.0, "a gas valve hurts it far more than the cloth (%.0f against %.0f)" % [h - r.hull, cloth])


func rule_stays_clear_of_buildings() -> void:
	var r := _one(Vector3(0, 20, 0))
	_who.set(&"hull", 1e6)
	var touched := {"n": 0, "what": ""}
	r.bag.body_entered.connect(func(b: Node) -> void:
		if b is StaticBody3D:
			touched.n += 1
			touched.what = str(r.bag.global_position))
	r.core.body_entered.connect(func(b: Node) -> void:
		if b is StaticBody3D:
			touched.n += 1
			touched.what = str(r.core.global_position))
	# Round the blocks and between them.
	var t := 0.0
	var way: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 0, 70), Vector3(70, 0, 70), Vector3(70, 0, 0), Vector3(0, 0, 0)]
	for i in 60 * 40:
		t += 4.5 / 60.0
		var k := fmod(t / 70.0, 4.0)
		var p := way[int(k)].lerp(way[int(k) + 1], fmod(k, 1.0))
		_who.global_position = Vector3(p.x, _who.global_position.y, p.z)
		await ticks(1)
	check(touched.n == 0, "it follows for 40 s between buildings and touches none (%d touches %s)" % [touched.n, touched.what])
	var off := Vector2(r.core.global_position.x - _who.global_position.x, r.core.global_position.z - _who.global_position.z).length()
	check(off < 45.0 and not r.dead, "and is still near (%.0f m)" % off)


func rule_fire_eats_the_bag() -> void:
	var r := _one(Vector3(0, 20, 0), false)
	var q := _one(Vector3(30, 20, 0), false)
	await ticks(60)
	r.react.burn(6.0, _who)
	q.react.burn(6.0, _who)
	await ticks(60)
	q.douse()
	await ticks(60 * 4)
	check(r.dead or r.holes.size() >= 3, "on fire, the cloth burns through again and again (%d holes in 5 s)" % r.holes.size())
	check(not q.dead and q.holes.is_empty(), "water puts it out before that")
	var down := await until(func() -> bool: return r.dead or r.core.global_position.y < 4.0, 8.0)
	check(down, "and it goes down in flames")


func rule_it_leaves_walls_alone() -> void:
	var r := _one(Vector3(0, 20, 0), false)
	await ticks(5)
	check(not r.react.walks and r.react.smash == 0.0, "it flies: it does not put its shoulder to buildings like a walker")


func rule_it_is_cheap() -> void:
	var r := _one(Vector3(0, 20, 0))
	_who.set(&"hull", 1e6)
	await ticks(60)
	var sum := 0
	r.set_physics_process(false)
	for i in 600:
		await get_tree().physics_frame
		var t := Time.get_ticks_usec()
		r._physics_process(1.0 / 60.0)
		sum += Time.get_ticks_usec() - t
	check(sum / 600.0 < 350.0, "its script takes less than 0.35 ms a tick (%.3f ms)" % (sum / 600000.0))


func _look(at: Vector3) -> void:
	var cam: Camera3D = _who.get(&"cam")
	cam.look_at(at, Vector3.UP if absf((at - cam.global_position).normalized().y) < 0.98 else Vector3.BACK)


func _wall(at: Vector3, box: Vector3) -> StaticBody3D:
	var w := StaticBody3D.new()
	w.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = box
	c.shape = b
	w.add_child(c)
	w.position = at
	get_child(0).add_child(w)
	return w


func rule_swung_on_the_grapple() -> void:
	var r := _one(Vector3(0, 19, -16), false)
	await ticks(60)
	var h := Haul.new()
	h.exo = _who
	add_child(h)
	_look(r.bag.global_position)
	var on := Grip.on(r.bag, r.bag.global_transform * Vector3(0, -1.0, -4.0))
	check(not on.is_haulable(), "in step it is too heavy to be swung: the hook only holds")
	r.open_up(2.0, &"trip")
	check(on.is_haulable(), "thrown out of step it can be")
	h.begin(on)
	await ticks(100)
	check(is_instance_valid(r) and not r.dead and h.is_active() and r.core.global_position.distance_to(h._pivot()) < h.length + 2.5, "then the grapple yanks it down and swings it (%.1f m)" % r.core.global_position.distance_to(h._pivot()))
	check(r.bomb_count() == 2, "the jerk throws two of its bombs off, two stay on (%d)" % r.bomb_count())
	_wall(Vector3(0, 12, -48), Vector3(40, 24, 2))
	_look(Vector3(0, 12, -48))
	await ticks(20)
	h.release()
	await until(func() -> bool: return not is_instance_valid(r) or r.dead, 3.0)
	check(is_instance_valid(r) and not r.dead and r.hull01() < 0.65 and r.hull01() > 0.5, "thrown into a wall, those two go off, and four tenths of it are gone (%.2f left)" % r.hull01())
	h.queue_free()


func rule_a_cable_on_it() -> void:
	var r := _one(Vector3(0, 20, 0), false)
	await ticks(60)
	var post := _wall(Vector3(14, 0.5, 0), Vector3.ONE)
	var line := Cable.new()
	add_child(line)
	line.link(Grip.on(r.bag, r.bag.global_transform * Vector3(2.6, -1.0, 2.0)), Grip.on(post, post.global_position), 12.0)
	line.reel_speed = 4.0
	line.pull_max = 40000.0
	var worst := 0.0
	var t := 0.0
	while t < 8.0 and not r.dead and r.core.global_position.y > 3.5:
		await ticks(1)
		t += 1.0 / 60.0
		worst = maxf(worst, r.bag.linear_velocity.length())
	check(t < 7.0 and worst < 15.0, "a winched cable on the bag pulls it down to the street, smoothly (%.1f s, at most %.0f m/s)" % [t, worst])
	line.queue_free()


func rule_the_puck_takes_its_bombs() -> void:
	var r := _one(Vector3(0, 17, -10), false)
	await ticks(60)
	var p := GravityPuck.new()
	p.exo = _who
	add_child(p)
	_look(r.core.global_position)
	p.press()
	await until(func() -> bool: return not is_instance_valid(r) or r.dead or r.bomb_count() <= 2, 5.0)
	check(not is_instance_valid(r) or r.dead or r.bomb_count() <= 2, "a gravity puck on it tears bombs off the rack")
	p.queue_free()


func rule_the_resonator() -> void:
	var r := _one(Vector3(0, 20, 0), false)
	await ticks(60)
	for i in 60 * 4:
		r.bag.shake(r.bag.global_transform * Vector3(-2.9, 0.5, 0.0), 1.0, 1.0 / 60.0)
		await ticks(1)
	check(r.holes.size() >= 1 and r.holes.size() <= 3, "a Resonator on the bag works a seam open every two seconds (%d)" % r.holes.size())
	var q := _one(Vector3(30, 20, 0), false)
	await ticks(60)
	for i in 60 * 4:
		q.core.shake(q.core.global_position, 1.0, 1.0 / 60.0)
		await ticks(1)
	check(q.bomb_count() == 2, "on the cab it shakes two bombs off the rack (%d left)" % q.bomb_count())
