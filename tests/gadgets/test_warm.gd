extends GadgetBench
## Nothing the gadgets show is made at the moment a button is pressed: it was all made and drawn
## behind the loading cover (core/warm.gd asks for the list).


func run() -> void:
	var kit := load("res://gadgets/kit.gd") as GDScript
	var has := kit.get_script_method_list().any(func(m: Dictionary) -> bool: return m.name == "warm_list")
	check(has, "The loading cover is told what the gadgets look like")
	if not has:
		return
	GadgetModels._made.clear()
	GadgetField._mats.clear()
	GadgetField._meshes.clear()
	var list: Array = kit.call(&"warm_list")
	var holder := Node3D.new()
	holder.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(holder)
	for t: Variant in list:
		var n := t as Node3D
		holder.add_child(n)
		n.global_position = Vector3(0, 90, 0)
		await get_tree().process_frame
		await get_tree().process_frame
		var seen := _drawn(n)
		check(seen > 0, "%s is drawn there (%d parts)" % [n.name, seen])
		n.queue_free()
	await get_tree().process_frame
	holder.queue_free()
	var made := GadgetModels._made.duplicate()
	var fields := GadgetField._mats.duplicate()
	await set_up()
	car(Vector3(4, 0.5, -12))
	var b := box(Vector3(-4, 0.5, -12), Vector3(1.4, 0.8, 1.0), 300.0)
	var p := post(Vector3(0, 2, -18), Vector3(2, 4, 1))
	await ticks(20)
	look(Vector3(4, 0.7, -12))
	await tap(&"tether")
	await ticks(20)
	look(p.global_position)
	await tap(&"tether")
	await ticks(30)
	await tap(&"resonator")
	await ticks(30)
	look(b.global_position)
	await tap(&"puck")
	await ticks(60)
	await tap(&"puck")
	await ticks(60)
	Input.action_press(&"palm")
	await ticks(60)
	Input.action_release(&"palm")
	await ticks(30)
	var late := GadgetModels._made.keys().filter(func(k: Variant) -> bool: return not made.has(k))
	check(late.is_empty(), "No press makes a model or a paint for the first time (%s)" % [late])
	check(GadgetField._mats.size() == fields.size(), "nor a field")
	await done()


func _drawn(n: Node) -> int:
	var sum := 0
	for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
		sum += int(g.is_visible_in_tree())
	return sum + int(n is GeometryInstance3D)
