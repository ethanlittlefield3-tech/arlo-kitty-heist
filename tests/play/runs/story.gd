extends PlayRun
## The whole story from the first prompt to the end card, with the bot playing. A robot the bot
## has not beaten after --mercy=20 seconds is beaten for it, so the story always gets to its end;
## when it does not, that is a bug. --from=fight1, --laps=2 (starts over and looks for leaks).

var _age := {}

func mode() -> StringName:
	return &"story"

func play() -> void:
	var laps := int(Game.args.get("laps", "1"))
	for lap in laps:
		var ok := await _lap(lap)
		numbers["lap%d" % (lap + 1)] = {
			"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
			"orphans": _orphans(), "memory_mb": int(OS.get_static_memory_usage() / 1048576.0), "left_behind": _left_behind()}
		if not ok or lap == laps - 1:
			break
		_age.clear()
		clock.on = false                     # building the block again is no tick of play
		Menu.emit_signal(&"restart")
		await ticks(10)
		var again := await standing()
		clock.on = true
		result(again, "The game starts over")
		if not again:
			return
	if numbers.has("lap2"):
		var last: Dictionary = numbers["lap%d" % laps]
		result(last.orphans <= numbers.lap1.orphans + 20, "Starting over leaves nothing behind", {"nodes_more": last.nodes - numbers.lap1.nodes, "objects_more": last.objects - numbers.lap1.objects, "orphans": last.orphans})

## Nodes outside the tree, without the rubble and the furniture that wait to be used again.
func _orphans() -> int:
	return _lost().size()

func _lost() -> Array[Node]:
	var out: Array[Node] = []
	for id in Node.get_orphan_node_ids():
		var o := instance_from_id(id) as Node
		if o == null or o.get_parent() != null:
			continue
		var made := o.get_script() as Script
		if not (o is Debris or made and made.resource_path == "res://city/inside/thing.gd"):
			out.append(o)
	return out

## What they are: name or script -> how many, the twelve most.
func _left_behind() -> Dictionary:
	var by := {}
	for o in _lost():
		var made := o.get_script() as Script
		var k := made.resource_path.get_file() if made else "%s %s" % [o.get_class(), str(o.name).rstrip("0123456789@")]
		by[k] = by.get(k, 0) + 1
	var most := by.keys()
	most.sort_custom(func(a: String, b: String) -> bool: return by[a] > by[b])
	var out := {}
	for k: String in most.slice(0, 12):
		out[k] = by[k]
	return out

func _lap(lap: int) -> bool:
	var mercy := float(Game.args.get("mercy", "20"))
	var limit := float(Game.args.get("limit", "900"))
	var stages := [str(Game.stage)]
	var over := [false]
	var on_stage := func(s: StringName) -> void: stages.append("%s@%d" % [s, int(time)])
	Game.stage_changed.connect(on_stage)
	var story: Story = get_tree().current_scene.get(&"story")
	if story == null:
		result(false, "There is a story")
		return false
	story.over.connect(func(_won: bool) -> void: over[0] = true)
	bot.on = true
	var t0 := time
	while not over[0] and time - t0 < limit:
		await ticks(30)
		if get_tree().paused:
			note("the game paused itself")
			get_tree().paused = false
		for r: Node3D in Game.robots():
			var id := r.get_instance_id()
			_age[id] = float(_age.get(id, 0.0)) + 0.5
			if _age[id] > mercy * (2.0 if r.get(&"hud_name") == "THE LANDLORD" else 1.0):
				_finish_off(r)
	Game.stage_changed.disconnect(on_stage)
	bot.on = false
	bot.rest()
	result(over[0], "The story gets to its end (lap %d)" % (lap + 1), {"stages": stages, "secs": int(time - t0), "deaths": story.deaths if is_instance_valid(story) else -1,
		"left": Game.robots().map(func(r: Node) -> String: return str(r.get(&"hud_name")))})
	return over[0]

func _finish_off(r: Node3D) -> void:
	var id := r.get_instance_id()
	var h := Hit.make(Hit.PILE, 1e6, r.global_position, Vector3.DOWN, Game.exo)
	if r.has_method(&"die"):
		r.call(&"die", h)
	else:
		Hit.deal(r, h)
	if is_instance_valid(r) and r.get(&"dead") != true and _age[id] > 90.0:
		note("a robot that will not die", r.global_position, str(r.get(&"hud_name")))
