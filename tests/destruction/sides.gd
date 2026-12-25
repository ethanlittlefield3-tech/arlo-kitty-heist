extends TestCase
## Whichever side of a real building loses its supports, the building goes over to that side or
## comes down, and ends as a heap that lies still. All five at once: also the worst there is for speed.
## Each side is a test file of its own (test_side_*.gd), so they run next to each other.

## What still moves when it should not.
func still_awake() -> void:
	var l := Wreck.moving.duplicate()
	l.sort_custom(func(x: Debris, z: Debris) -> bool: return x.quiet < z.quiet)
	for d: Debris in l.slice(0, 6):
		var st := PhysicsServer3D.body_get_direct_state(d.get_rid())
		if d.topple:
			print("    goes over: %.0f kg, theta %.2f of %.2f, omega %.3f, %.1f s, tall %.1f wide %.1f" % [d.kg, d.topple.theta, d.topple._stop, d.topple.omega, d.topple._t, d.topple._tall, d.topple._wide])
		print("    awake: %.0f kg, v %.2f, w %.2f, quiet %.1f s, y %.1f, touches %d, deep %d, in space %s, frozen %s, asleep %s, mask %d" % [d.kg, d.linear_velocity.length(), d.angular_velocity.length(), d.quiet, d.global_position.y, st.get_contact_count(), d._deep, PhysicsServer3D.body_get_space(d.get_rid()).is_valid(), d.freeze, d.sleeping, d.collision_mask])

var side := 0

const FIVE: Array[StringName] = [&"tower", &"exchange", &"halden", &"garage", &"lot9"]
const SIDES: Array[Vector3] = [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]

func run() -> void:
	var show: GDScript = load("res://destruction/test/show.gd")
	for n in [side]:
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
			# One slice that peels off a tall building is not the building yet: then the next row goes.
			if went_kg[id] > maxf(150000.0, (h as Breakable).full_kg * 0.05) and not went.has(id):
				went[id] = Wreck.now
		Wreck.let_go.connect(note)
		for row in 4:
			for id in FIVE:
				if not went.has(id):
					rows[id] = row + 1
					show.call(&"knock_side", up[id], dir, 1, 0)
			if went.size() == FIVE.size():
				break
			for i in 60 * 3:
				var t := Time.get_ticks_usec()
				await get_tree().physics_frame
				var ms := (Time.get_ticks_usec() - t) / 1000.0
				slowest = maxf(slowest, ms)
				all += 1
				if ms > 16.0: slow += 1
				most = maxi(most, Wreck._awake)
		for i in 60 * 20:
			if i > 60 * 8 and Wreck._awake < 12:
				break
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
			check(float(went_kg.get(id, 0.0)) > h.full_kg * 0.05, "side %d of %s: with its supports out it goes" % [n, id])
			var floors := {}
			if big:
				for p in big.parts:
					if h.role[p] == Breakable.SLAB:
						floors[h.level[p]] = true
			check(big == null or big.kg < 150000.0 or lean > 7.0 or floors.size() < 2, "side %d of %s: nothing big comes to rest upright" % [n, id])
		still_awake()
		check(Wreck._awake < 12, "side %d: the heaps lie still" % n)
		y.queue_free()
		await ticks(5)
