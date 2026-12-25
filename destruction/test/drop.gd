extends Node3D
## The slow ticks of a falling building, one by one, with what was in each.
##   godot --headless --path . --fixed-fps 60 res://destruction/test/drop.tscn -- --house=exchange
## --side=0..3   which side loses its supports, --rows=2 how many rows of them
## --who         every second from the sixth on: what still moves, and how fast
## --secs=14     how long to look, --top=12 how many of the slowest ticks to list, --quality=0..2

var clock := SpeedClock.new()

func _ready() -> void:
	var a: Dictionary = Game.args
	Game.arena = self
	RenderingServer.render_loop_enabled = false
	seed(int(a.get("seed", "5")))
	add_child((load("res://city/city.tscn") as PackedScene).instantiate())
	await get_tree().process_frame
	Wreck.prepare()
	add_child(clock)
	Wreck.quality = int(a.get("quality", "1"))
	var house: Breakable
	for h in Wreck.houses:
		if h.plan.id == StringName(a.get("house", "exchange")):
			house = h
	for i in 30:
		await get_tree().physics_frame
	var way: Vector3 = [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)][int(a.get("side", "0"))]
	var went := [-1]
	Wreck.let_go.connect(func(_h: Node, _at: Vector3, kg: float) -> void:
		if kg > 100000.0 and went[0] < 0:
			went[0] = clock.scripts.size())
	if a.has("measure") and EngineDebugger.is_active():
		EngineDebugger.send_message("speed:step", [""])
		EngineDebugger.send_message("speed:step", ["the fall"])
	var stick := yardstick()
	clock.clear()
	Wreck.costs.clear()
	Wreck.counting = true
	var tick0 := Engine.get_physics_frames()
	preload("res://destruction/test/show.gd").knock_side(house, way, int(a.get("rows", "2")), 0)
	var n := int(float(a.get("secs", "14")) * 60.0)
	var most := 0
	var rest := n                      # the tick from which on hardly anything moves
	var under := {}                    # pieces that were in the ground
	for i in n:
		await get_tree().physics_frame
		most = maxi(most, Wreck._awake)
		if Wreck.moving.size() > 3:
			rest = i + 1
		for d in Wreck.live:
			if d.house and d.topple == null and d.global_position.y < -2.0:
				under[[d.slot, d.born]] = true
		if a.has("who") and i % 60 == 0 and i >= 360:
			_who_moves(i / 60)
	Wreck.counting = false
	var by := {}                      # tick -> {what: ms}
	var sum := {}
	for c in Wreck.costs:
		var t: int = c[0] - tick0
		if not by.has(t):
			by[t] = {}
		by[t][c[1]] = float(by[t].get(c[1], 0.0)) + c[2]
		sum[c[1]] = float(sum.get(c[1], 0.0)) + c[2]
	var order := range(clock.scripts.size())
	order.sort_custom(func(x: int, y: int) -> bool: return clock.scripts[x] > clock.scripts[y])
	var over := 0
	for x in clock.scripts:
		over += 1 if x > 6.0 else 0
	var sorted := clock.scripts.duplicate()
	sorted.sort()
	var phys := clock.physics.duplicate()
	phys.sort()
	print("yardstick %.2f and %.2f ms (this machine changes its speed: compare only runs that are alike)" % [stick, yardstick()])
	print("DROP %s: %d parts, went after %.2f s, at rest after %.1f s, %d still move, %d were in the ground, most awake %d | scripts usual %.2f, 1 in 100 %.1f, worst %.1f ms, %d of %d ticks over 6 | physics %.2f, %.1f, %.1f" % [house.name, house.count, went[0] / 60.0, rest / 60.0, Wreck.moving.size(), under.size(), most,
		sorted[sorted.size() / 2], sorted[int(sorted.size() * 0.99)], sorted[-1], over, sorted.size(), phys[phys.size() / 2], phys[int(phys.size() * 0.99)], phys[-1]])
	for i in mini(int(a.get("top", "12")), order.size()):
		var t: int = order[i]
		print("  %6.2f s  scripts %5.1f physics %4.1f  %s" % [(t - went[0]) / 60.0, clock.scripts[t], clock.physics[t], _list(by.get(t, {}), 0.4)])
	print("  in all: ", _list(sum, sum.values().max() * 0.03 if not sum.is_empty() else 0.0))
	get_tree().quit()

func _who_moves(sec: int) -> void:
	var by := [0, 0, 0, 0]                 # faster than 1, 0.3, 0.1 m/s, slower
	var all: Array[Debris] = Wreck.moving.duplicate()
	for d in all:
		var v := d.linear_velocity.length()
		by[0 if v > 1.0 else 1 if v > 0.3 else 2 if v > 0.1 else 3] += 1
	all.sort_custom(func(x: Debris, y: Debris) -> bool: return x.linear_velocity.length_squared() > y.linear_velocity.length_squared())
	print("   %2d s: %d move, faster than 1 / 0.3 / 0.1 m/s / slower: %s, %d heavy, %d topple, %d bedded, %d others" % [sec, all.size(), by, all.filter(func(d: Debris) -> bool: return d.kg > Wreck.HEAVY).size(),
		all.filter(func(d: Debris) -> bool: return d.topple != null).size(), Wreck.bedded.size(), Wreck.others.filter(func(b: Variant) -> bool: return is_instance_valid(b) and not b.sleeping and not b.freeze).size()])
	var why := {}
	for d in all:
		if d.linear_velocity.length() > 0.2 or d.topple:
			continue
		var st := PhysicsServer3D.body_get_direct_state(d.get_rid())
		var r := "asleep" if d.sleeping else "may not sleep" if not d.can_sleep else "turns" if d.angular_velocity.length_squared() > 0.6 else "touches nothing" if st == null or st.get_contact_count() == 0 else "a blow just now" if d.quiet < 0.35 else "a blow half a second ago" if d.quiet < 0.6 else "woken by a neighbour"
		why[r] = int(why.get(r, 0)) + 1
	print("        of the slow ones: ", why)
	for b in Wreck.others:
		if is_instance_valid(b) and not b.sleeping and not b.freeze and sec >= 10:
			var on := PackedStringArray()
			var st := PhysicsServer3D.body_get_direct_state(b.get_rid())
			for i in st.get_contact_count():
				var c := st.get_contact_collider_object(i)
				on.append("%s%s" % [c.name if c is Node else "?", " (%.0f kg, awake %s)" % [c.kg, not c.sleeping] if c is Debris else " (awake %s)" % not c.sleeping if c is RigidBody3D else ""])
			print("        other: %s %.0f kg at %s, %.3f m/s, turns %.3f, may sleep %s, shapes %d, touches %s" % [b.name, b.mass, b.global_position.snapped(Vector3.ONE * 0.1), b.linear_velocity.length(), b.angular_velocity.length(), b.can_sleep, PhysicsServer3D.body_get_shape_count(b.get_rid()), ", ".join(on)])
	for d in all.slice(0, 4) + all.filter(func(x: Debris) -> bool: return x.kg > Wreck.HEAVY).slice(0, 3):
		print("        %.0f kg at %s, %.2f m/s, turns %.2f, quiet %.1f s, kinds %s, touches %d" % [d.kg, d.global_position.snapped(Vector3.ONE * 0.1), d.linear_velocity.length(), d.angular_velocity.length(), d.quiet, d.parts.size(), d.get_contact_count()])

## How long some fixed work takes on this machine right now.
func yardstick() -> float:
	var best := INF
	for round in 5:
		var t := Time.get_ticks_usec()
		var x := Vector3.ONE
		for i in 20000:
			x = x.cross(Vector3(i, 1, 2)).normalized()
		best = minf(best, (Time.get_ticks_usec() - t) / 1000.0)
	return best

func _list(d: Dictionary, least: float) -> String:
	var names := d.keys()
	names.sort_custom(func(x: String, y: String) -> bool: return d[x] > d[y])
	var out := PackedStringArray()
	for k: String in names:
		if d[k] >= least:
			out.append("%s %.1f" % [k, d[k]])
	return ", ".join(out)
