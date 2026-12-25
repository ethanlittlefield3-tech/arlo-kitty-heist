extends Node3D
## The slow ticks of a falling building, one by one, with what was in each.
##   godot --headless --path . --fixed-fps 60 res://destruction/test/drop.tscn -- --house=exchange
## --side=0..3   which side loses its supports, --rows=2 how many rows of them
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
	for i in n:
		await get_tree().physics_frame
		most = maxi(most, Wreck._awake)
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
	print("DROP %s: %d parts, went after %.2f s, most awake %d | scripts usual %.2f, 1 in 100 %.1f, worst %.1f ms, %d of %d ticks over 6 | physics %.2f, %.1f, %.1f" % [house.name, house.count, went[0] / 60.0, most,
		sorted[sorted.size() / 2], sorted[int(sorted.size() * 0.99)], sorted[-1], over, sorted.size(), phys[phys.size() / 2], phys[int(phys.size() * 0.99)], phys[-1]])
	for i in mini(int(a.get("top", "12")), order.size()):
		var t: int = order[i]
		print("  %6.2f s  scripts %5.1f physics %4.1f  %s" % [(t - went[0]) / 60.0, clock.scripts[t], clock.physics[t], _list(by.get(t, {}), 0.4)])
	print("  in all: ", _list(sum, sum.values().max() * 0.03 if not sum.is_empty() else 0.0))
	get_tree().quit()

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
