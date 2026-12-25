extends TestCase
## Does a loose block still hang together after it lost something? The game asks this all the time
## while a building falls, so it only looks round what was lost. Here the quick way has to find
## the same as a slow one that looks at every piece, each time, on a whole house in the air.

var b: Breakable
var d: Debris
var rng := RandomNumberGenerator.new()
var looked := 0              # how many pieces the last search looked at

## The whole search in one go: the pieces that no longer hang on, as [parts, chunks] each.
func apart() -> Array[Array]:
	var x := Hang.new(b, d)
	x.go(1 << 30)
	looked = x.looked
	return x.came_off()

## Everything the element is joined to in the body: looks at all there is, slowly.
func joined(e: int, all: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	var p := e >> 6
	var c := (e & 63) - 1
	var list := PackedInt32Array()
	list.append_array(b.touch[p])
	list.append_array(b.hung[p])
	if not b._structural(p):
		list.append_array(b.on[p])
	if c >= 0:
		for o in b.kind[p].near[c]:
			if all.has(p * 64 + o + 1):
				out.append(p * 64 + o + 1)
	for q in list:
		if all.has(q * 64):
			if c < 0 or b.box[q].grow(Breakable.TOUCH + 0.03).intersects(b._chunk_box(p, c)):
				out.append(q * 64)
		elif b.state[q] == Breakable.CUT and b._structural(q):
			for o in b.kind[q].n:
				if not all.has(q * 64 + o + 1):
					continue
				var its := b._chunk_box(q, o)
				if (c < 0 and b.box[p].grow(Breakable.TOUCH + 0.03).intersects(its)) or (c >= 0 and b._chunk_box(p, c).grow(Breakable.TOUCH).intersects(its)):
					out.append(q * 64 + o + 1)
	return out

func weight(e: int) -> float:
	return b.kg[e >> 6] * (1.0 if (e & 63) == 0 else b.kind[e >> 6].share[(e & 63) - 1])

## The slow way: every piece of the body, group by group, each sorted.
func slowly() -> Array:
	var all := {}
	for p in d.parts:
		all[p * 64] = true
	for e in d.bits:
		all[e + 1] = true
	var groups := []
	var seen := {}
	for e0: int in all:
		if seen.has(e0):
			continue
		var group := PackedInt32Array([e0])
		seen[e0] = true
		var i := 0
		while i < group.size():
			for x in joined(group[i], all):
				if not seen.has(x):
					seen[x] = true
					group.append(x)
			i += 1
		group.sort()
		groups.append(group)
	return groups

func named(whole: PackedInt32Array, loose: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for p in whole:
		out.append(p * 64)
	for e in loose:
		out.append(e + 1)
	out.sort()
	return out

## Takes a few pieces that lie together out of the block, the way the game does.
func lose(n: int) -> void:
	var all := {}
	for p in d.parts:
		all[p * 64] = true
	for e in d.bits:
		all[e + 1] = true
	var keys := all.keys()
	var e0: int = keys[rng.randi() % keys.size()]
	# Some whole parts are cut first: then only chunks of them go.
	if (e0 & 63) == 0 and b.kind[e0 >> 6].n > 1 and rng.randf() < 0.7:
		if b._cut(e0 >> 6):
			all.erase(e0)
			for c in b.kind[e0 >> 6].n:
				all[e0 + c + 1] = true
			e0 += 1 + rng.randi() % b.kind[e0 >> 6].n
	var gone := PackedInt32Array([e0])
	var i := 0
	while i < gone.size() and gone.size() < n:
		for x in joined(gone[i], all):
			if not gone.has(x) and gone.size() < n and rng.randf() < 0.8:
				gone.append(x)
		i += 1
	without(gone)

func run() -> void:
	for id: StringName in [&"tower", &"halden"]:
		await house(id)
		await halves(id)
		await while_it_breaks(id)
		await breaks_twice(id)
		await starts_over(id)

## The upper half of a block that breaks its back is made ready first, for a few ticks: one of them.
func on_with_it() -> void:
	for n: NewBlock in Wreck.making.duplicate():
		n.work()

## A block that breaks its back is two blocks that nobody has looked at yet. Each needs a look only
## along the break, and again that has to find what looking at everything finds.
func halves(id: StringName) -> void:
	rng.seed = 11
	var y := await up(id)
	var same := true
	var cuts := 0
	var most := 0
	var us := 0
	var pieces := 0
	while cuts < 16 and d.count() > 60:
		for i in 3:
			lose(1 + rng.randi() % 20)
		var before := Wreck.live.duplicate()
		var had := d.count()
		b._snap(d)
		while not Wreck.making.is_empty():
			on_with_it()
		if d.count() == had:
			break
		cuts += 1
		var both: Array[Debris] = [d]
		for o: Debris in Wreck.live:
			if o.house == b and not before.has(o) and o.count() > 30:
				both.append(o)
		var next := d
		for o in both:
			d = o
			d.freeze = true
			pieces += d.count()
			var groups := slowly()
			var knew := d.sure
			var t := Time.get_ticks_usec()
			var off := apart()
			t = Time.get_ticks_usec() - t
			us = maxi(us, t)
			most = maxi(most, looked)
			same = same and knew and off.size() == groups.size() - 1
			for g: Array in off:
				same = same and groups.has(named(g[0], g[1]))
			b.let_off(d, off)
			d.torn = 0.0
			if d.house and d.count() > next.count():
				next = d
		d = next
	print("%s: %d breaks between two storeys, %d pieces in the halves together, looked at %d at most, %.1f ms at most" % [id, cuts, pieces, most, us / 1000.0])
	check(cuts > 2, "%s: its back was broken often enough (%d times)" % [id, cuts])
	check(same, "%s: looking along the break finds every piece that no longer hangs on" % id)
	y.queue_free()
	await ticks(2)

## In play the search takes many ticks, and the block goes on breaking all the while: pieces leave
## it, parts are cut up, its back breaks. When all of that is over no loose body may hold a piece
## that hangs on to nothing.
func while_it_breaks(id: StringName) -> void:
	rng.seed = 5
	seed(5)
	var y := await up(id)
	var between := 0
	var snaps := 0
	var us := 0
	for i in 160:
		var all := bodies()
		all.sort_custom(func(x: Debris, z: Debris) -> bool: return x.count() > z.count())
		d = all[rng.randi() % mini(all.size(), 4)] if rng.randf() < 0.3 else all[0]
		if d.count() < 60:
			d = all[0]
		if d.count() < 60:
			break
		if d.hang:
			between += 1
		on_with_it()
		if i % 23 == 11:
			b._snap(d)
			snaps += int(not Wreck.making.is_empty())
		else:
			lose(1 + rng.randi() % 14 if i % 9 else 60)
			if d.house and d.count() > 0 and rng.randf() < 0.3 and not d.parts.is_empty():
				b._cut(d.parts[rng.randi() % d.parts.size()])
		if d.house:
			b._come_apart(d)
		for o in bodies():
			if o.hang or o.torn > 0.0:
				var t := Time.get_ticks_usec()
				b.look_on(o, 12)
				us = maxi(us, Time.get_ticks_usec() - t)
	look_to_the_end()
	var bad := 0
	var n := 0
	for o in bodies():
		d = o
		n += 1
		bad += int(slowly().size() != 1)
	print("%s: %d losses in the middle of a search, %d broken backs, %.1f ms at most for 12 pieces and what came off" % [id, between, snaps, us / 1000.0])
	check(between > 40 and snaps > 1, "%s: it lost enough while the search went on" % id)
	check(bad == 0, "%s: afterwards nothing holds a piece that hangs on to nothing (%d of %d do)" % [id, bad, n])
	y.queue_free()
	await ticks(2)

## A block breaks in two between two storeys, and before the search has come far, it does so again
## two storeys further down. None of the three parts may stay with another.
func breaks_twice(id: StringName) -> void:
	rng.seed = 3
	seed(3)
	var y := await up(id)
	b.look_on(d, 1 << 30)                    # it is known to hang together before
	var top := 0
	for p in d.parts:
		top = maxi(top, b.level[p])
	without(fence(here(), above(top / 2 + 1)))
	b._come_apart(d)
	b.look_on(d, 30)
	check(d.hang != null, "%s: the search for the first break is not through yet" % id)
	without(fence(here(), above(top / 2 - 1)))
	b._come_apart(d)
	var big := 0
	for g: PackedInt32Array in slowly():
		big += int(g.size() > 100)
	look_to_the_end()
	var bad := 0
	for o in bodies():
		d = o
		bad += int(slowly().size() != 1)
	check(big > 1, "%s: it broke into big parts (%d)" % [id, big])
	check(bad == 0, "%s: a block that breaks again during the search is not left in two parts (%d are)" % [id, bad])
	y.queue_free()
	await ticks(2)

## The player starts over while the upper half of a block is made ready: the scene goes, and with it
## the body that was to be that half.
func starts_over(id: StringName) -> void:
	var y := await up(id)
	b._snap(d)
	check(Wreck.making.size() == 1, "%s: its back breaks" % id)
	var it: NewBlock = Wreck.making[0]
	while not it.inside:
		on_with_it()
	check(it.d.is_inside_tree(), "%s: the upper half is in the scene already" % id)
	y.free()
	await ticks(2)
	check(Wreck.making.is_empty(), "%s: with the scene goes what was to break off" % id)
	var gone := 0
	for i in Wreck._pool.size():
		gone += int(not is_instance_valid(Wreck._pool[i]))
	check(gone == 0, "%s: and the next game gets none of its bodies (%d of %d)" % [id, gone, Wreck._pool.size()])

func above(storey: int) -> Dictionary:
	var out := {}
	for e: int in here():
		if b.level[e >> 6] > storey:
			out[e] = true
	return out

## The pieces of the block that it is about.
func here() -> Dictionary:
	var all := {}
	for p in d.parts:
		all[p * 64] = true
	for e in d.bits:
		all[e + 1] = true
	return all

## What lies against them.
func fence(all: Dictionary, inside: Dictionary) -> PackedInt32Array:
	var out := {}
	for e: int in inside:
		for x in joined(e, all):
			if not inside.has(x):
				out[x] = true
	return PackedInt32Array(out.keys())

## [parts, chunks]
func sorted(list: Array) -> Array:
	var whole := PackedInt32Array()
	var loose := PackedInt32Array()
	for e: int in list:
		if (e & 63) == 0: whole.append(e >> 6)
		else: loose.append(e - 1)
	return [whole, loose]

func without(gone: PackedInt32Array) -> void:
	var g := sorted(Array(gone))
	b._take_out(d, g[0], g[1])
	for p: int in g[0]:
		b.state[p] = Breakable.GONE
	for e: int in g[1]:
		(b.bits[e >> 6] as Breakable.Bits).where[e & 63] = -1

func look_to_the_end() -> void:
	for i in 4000:
		var busy := false
		for o in bodies():
			if o.hang or o.torn > 0.0:
				busy = true
				b.look_on(o, 40)
		if not busy:
			return

func bodies() -> Array[Debris]:
	var out: Array[Debris] = []
	for o: Debris in Wreck.live:
		if o.house == b:
			o.freeze = true
			out.append(o)
	return out

## The whole building as one loose block in the air, with holes in it.
func up(id: StringName) -> Node3D:
	d = null
	var y := yard(false)
	Game.arena = y
	for plan in CityPlans.all():
		if plan.id == id:
			b = Breakable.build(plan, y)
	Wreck.prepare()
	await ticks(3)
	# It has holes in it before it comes loose.
	var holes := 0
	while holes < 14:
		var p := rng.randi() % b.count
		if b._structural(p) and b.kind[p].n > 3 and b.state[p] <= Breakable.CUT:
			b.strike(b._chunk_box(p, rng.randi() % b.kind[p].n).get_center(), Vector3.RIGHT, 260.0, 1.8, b.storey_of[b.level[p]], p)
			holes += 1
	b.let_all_go()
	for o in Wreck.live:
		if o.house == b and (d == null or o.count() > d.count()):
			d = o
	d.freeze = true
	return y

func house(id: StringName) -> void:
	rng.seed = 7
	var y := await up(id)
	var all := d.count()
	check(all > 400, "%s: the whole building is one loose block (%d pieces)" % [id, all])

	var same := true
	var heaviest := true
	var splits := 0
	var whole_ones := 0
	var looks := 0
	var most := 0
	var long_us := 0
	var long_ones := 0
	var quick_us := 0
	var slow_us := 0
	var rounds := 0
	while same and rounds < 260 and d.count() > 60:
		rounds += 1
		lose(1 + rng.randi() % 14 if rounds % 9 else 60)
		var t := Time.get_ticks_usec()
		var groups := slowly()
		slow_us += Time.get_ticks_usec() - t
		var knew := rounds % 10 != 0
		if not knew:
			d.sure = false               # as if nobody knew it: this one goes through all of it
		t = Time.get_ticks_usec()
		var off := apart()
		t = Time.get_ticks_usec() - t
		if not knew:
			long_us += t
			long_ones += 1
		else:
			quick_us += t
			if off.is_empty():
				whole_ones += 1
				looks += looked
				most = maxi(most, looked)
		var came := []
		var top := 0.0
		for g: Array in off:
			came.append(named(g[0], g[1]))
			top = maxf(top, b.weight_of(g[0], g[1]))
		# What came off is a whole group each, and all but one of the groups came off.
		same = came.size() == groups.size() - 1
		for g: PackedInt32Array in came:
			same = same and groups.has(g)
		for g: PackedInt32Array in groups:
			if not came.has(g):
				var stays := 0.0
				for e in g:
					stays += weight(e)
				heaviest = heaviest and stays >= top - 0.01
		if not off.is_empty():
			splits += 1
		for g: Array in off:
			b._take_out(d, g[0], g[1])
			for p in g[0]:
				b.state[p] = Breakable.GONE
			for e in g[1]:
				(b.bits[e >> 6] as Breakable.Bits).where[e & 63] = -1
		d.lost.clear()
		d.sure = true
	print("%s: %d losses, %d broke the block apart. Quick way %.2f ms each (%.1f for a block nobody knows), slow way %.1f. Where nothing came off it looked at %d of %d pieces, %d at most" % [id, rounds, splits, quick_us / 1000.0 / maxi(rounds - long_ones, 1), long_us / 1000.0 / maxi(long_ones, 1), slow_us / 1000.0 / rounds, looks / maxi(whole_ones, 1), all, most])
	check(rounds > 60 and splits > 25, "%s: enough was tried: %d losses, %d breaks" % [id, rounds, splits])
	check(same, "%s: looking only round what was lost finds every piece that no longer hangs on" % id)
	check(heaviest, "%s: and the heaviest piece is the one that stays" % id)
	check(looks / maxi(whole_ones, 1) < all / 6, "%s: without looking at most of the block" % id)
	y.queue_free()
	await ticks(2)
