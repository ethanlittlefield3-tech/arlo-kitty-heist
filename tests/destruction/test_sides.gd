extends TestCase
## Whichever side of a real building loses its supports, the building goes over to that side or
## comes down, and ends as a heap that lies still. All five at once: also the worst there is for speed.
## `--side=0` to `3` plays one side only.

const FIVE: Array[StringName] = [&"tower", &"exchange", &"halden", &"garage", &"lot9"]
const SIDES: Array[Vector3] = [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]

func run() -> void:
	var show: GDScript = load("res://destruction/test/show.gd")
	for n in SIDES.size():
		if Game.args.has("side") and int(Game.args.side) != n:
			continue
		var dir := SIDES[n]
		var y := yard(false)
		Game.arena = y
		var up := {}
		for plan in CityPlans.all():
			if plan.id in FIVE:
				up[plan.id] = Breakable.build(plan, y)
		Wreck.prepare()
		await ticks(5)
		var went := {}
		var rows := {}
		var most := 0
		var slowest := 0.0
		var slow := 0
		var all := 0
		var went_kg := {}
		var note := func(h: Node, _at: Vector3, kg: float) -> void:
			var id: StringName = (h as Breakable).plan.id
			went_kg[id] = float(went_kg.get(id, 0.0)) + kg
			if kg > 150000.0 and not went.has(id):
				went[id] = Wreck.now
		Wreck.let_go.connect(note)
		for row in 4:
			for id in FIVE:
				if not went.has(id):
					rows[id] = row + 1
					show.call(&"knock_side", up[id], dir, 1, 0)
			for i in 60 * 3:
				var t := Time.get_ticks_usec()
				await get_tree().physics_frame
				var ms := (Time.get_ticks_usec() - t) / 1000.0
				slowest = maxf(slowest, ms)
				all += 1
				if ms > 16.0: slow += 1
				most = maxi(most, Wreck._awake)
		for i in 60 * 9:
			var t := Time.get_ticks_usec()
			await get_tree().physics_frame
			var ms := (Time.get_ticks_usec() - t) / 1000.0
			slowest = maxf(slowest, ms)
			all += 1
			if ms > 16.0: slow += 1
			most = maxi(most, Wreck._awake)
		Wreck.let_go.disconnect(note)
		print("side %d: most awake %d, loose %d, slowest tick %.1f ms, %d of %d ticks over 16 ms, awake at the end %d" % [n, most, Wreck.live.size(), slowest, slow, all, Wreck._awake])
		for id in FIVE:
			var h: Breakable = up[id]
			var big: Debris = null
			for d in Wreck.live:
				if d.house == h and (big == null or d.kg > big.kg):
					big = d
			var lean := rad_to_deg(big.lean()) if big else 0.0
			print("  %s: %d rows, went %s, %.0f%% came down, biggest block %.0f t of %.0f leans %.0f%s, standing %.0f t" % [id, rows[id], "%.1f s ago" % (Wreck.now - went[id]) if went.has(id) else "NOT", 100.0 * float(went_kg.get(id, 0.0)) / h.full_kg, big.kg / 1000.0 if big else 0.0, h.full_kg / 1000.0, lean, " settled" if big and big.settled else "", h.stands_kg / 1000.0])
			check(float(went_kg.get(id, 0.0)) > h.full_kg * 0.1, "side %d of %s: with its supports out it goes" % [n, id])
			check(big == null or big.kg < 150000.0 or lean > 7.0, "side %d of %s: nothing big comes to rest upright" % [n, id])
		check(Wreck._awake < 12, "side %d: the heaps lie still" % n)
		y.queue_free()
		await ticks(5)
