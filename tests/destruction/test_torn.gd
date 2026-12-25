extends TestCase
## Where a part comes off its neighbours it is torn off: rough edges, not a clean plate.

func run() -> void:
	var y := yard(false)
	Game.arena = y
	var b := Breakable.build(ToyBuilding.plan(4, 3, 5), y)
	Wreck.prepare()
	await ticks(5)
	var had := Wreck.torn_tris
	var p := -1
	for i in b.count:
		if b.role[i] == Breakable.SLAB and b.level[i] == 3 and b.kind[i].n >= 4 and b.touch[i].size() >= 4:
			p = i
			break
	var d := b._let_go(PackedInt32Array([p]), PackedInt32Array(), Vector3.ZERO, Vector3.ZERO)
	for i in 30:
		if Wreck._tears.is_empty():
			break
		await ticks(1)
	check(b.torn.has(p), "a floor that comes off its house is torn at the sides where it hung")
	var others := 0
	for q: int in b.torn:
		if q != p:
			others += 1
	check(others > 0, "what it hung on is torn there too")
	check(Wreck._table[14] == 0.0 and Wreck._table[d.slot * 16 + 14] == 1.0, "the lamps on a loose floor are out, those in the house burn")
	check(b._mm_buf[b._mm_of[p]][b._at[p] * 20 + 17] == 2.0, "a torn part is not drawn whole as well")

	var gone: int = b.torn[p][0]
	var missing := 0
	for c in b.kind[p].n:
		missing += (gone >> c) & 1
	check(missing > 0 and missing < b.kind[p].n * 0.6, "something of it is missing, and more than a third is left")
	var bt := b._cut(p)
	var same := true
	for c in b.kind[p].n:
		same = same and (bt.where[c] == -1) == ((gone >> c) & 1 == 1)
	check(same and bt.alive == b.kind[p].n - missing and d.bits.size() == bt.alive and not b.torn.has(p),
		"a torn part that is hit breaks up into what was left of it")

	# A block in the making that is called off again shows its parts where they are.
	var list := PackedInt32Array()
	for i in b.count:
		if b.state[i] <= Breakable.CUT and b.level[i] > 3:
			list.append(i)
	var f := Fall.new(b, list, false)
	b._comes_down(f)
	for i in 3:
		await ticks(1)
	if not f.done:
		b.stop_falls()
	await ticks(20)
	var right := true
	for q: int in b.torn:
		if b.state[q] == Breakable.WHOLE:
			var s: Wreck.CutSet = Wreck._cut_sets[b.kind[q]]
			right = right and s.buf[b.torn[q][1] * 20 + 18] == b.home_slot
	check(right, "a fall that is called off leaves torn parts in their place")

	b.queue_free()
	await ticks(3)
	check(Wreck.torn_tris == had, "a house that goes takes its torn parts along")
