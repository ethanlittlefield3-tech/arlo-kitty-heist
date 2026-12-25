extends FinishCase
## Nothing that a finishing move shows is made in the middle of a fight: all of it was drawn once
## behind the loading picture (core/warm.gd asks for the list).

func run() -> void:
	var script := load("res://robots/finish/hands.gd") as GDScript
	var has := script.get_script_method_list().any(func(m: Dictionary) -> bool: return m.name == "warm_list")
	check(has, "The loading picture is told what tearing and finishing look like")
	if not has:
		return
	var holder := Node3D.new()
	holder.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(holder)
	var paints := {}
	for t: Variant in script.call(&"warm_list"):
		var n := t as Node3D
		check(n != null, "It is a list of things to draw")
		if n == null:
			continue
		holder.add_child(n)
		n.global_position = Warm.HIGH_UP + Vector3(0, -8, -26)
		await get_tree().process_frame
		await get_tree().process_frame
		var all := n.find_children("*", "MeshInstance3D", true, false)
		if n is MeshInstance3D:
			all.append(n)
		for m: MeshInstance3D in all:
			if m.mesh != null and m.mesh.get_surface_count() > 0:
				for i in m.mesh.get_surface_count():
					paints[m.get_active_material(i)] = true
		n.queue_free()
	await get_tree().process_frame
	holder.queue_free()
	check(paints.has(RipCords.paint()), "The cables")
	check(paints.has(HeartCore._glow), "a heart that burns")
	check(paints.has(BrokenBall.room()), "the room inside a robot's glass ball")
	var gap := paints.keys().filter(func(m: Variant) -> bool: return m is ShaderMaterial and BrokenBall._gaps.values().has(m))
	check(gap.size() == 1, "and the Landlord's paint with a hole in it")
