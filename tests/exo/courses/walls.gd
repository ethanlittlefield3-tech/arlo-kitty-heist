extends Node
## Rams the walls of every building from the street and says what gave way and how far it got.
var d: Node

func run() -> void:
	for id: StringName in [&"exchange", &"halden", &"garage", &"tower", &"lot9"]:
		var plan: CityPlan = CityPlans.get_plan(id)
		var mid: Vector3 = plan.xf * plan.bounds.get_center()
		var half: Vector3 = plan.bounds.size * 0.5
		for side: Vector3 in [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)]:
			var out := (plan.xf.basis * side).normalized()
			var reach := absf((plan.bounds.size * 0.5).dot(side)) + 9.0
			for off: float in [-5.0, 6.5]:
				var across := out.cross(Vector3.UP)
				var at := Vector3(mid.x, 0.3, mid.z) + out * reach + across * off
				await _ram(id, at, -out)

func _ram(id: StringName, at: Vector3, way: Vector3) -> void:
	var exo: Exo = d.exo
	exo.respawn(Transform3D(Basis.looking_at(way, Vector3.UP), at))
	await d.ticks(20)
	var seen: Dictionary = exo.aim(30.0)
	if seen.is_empty():
		d.say("%s: nothing there" % id)
		return
	var part: Dictionary = seen.collider.part_info(seen.shape) if seen.collider.has_method(&"part_info") else {}
	d.want.move = Vector2(0, 1)
	var broke := [0, ""]
	var see := func(h: Hit) -> void:
		broke[0] += int(h.broke)
		broke[1] += " %.0f%s" % [h.amount, "!" if h.broke else ""]
	exo.pile_hit.connect(see)
	var line := ""
	for n in 2:
		d.want.pile = true
		await d.ticks(66)
		d.want.pile = false
		await d.ticks(50)
		line += " | after ram %d: %.1f m on, %.1f m/s" % [n + 1, (exo.global_position - at).dot(way), exo.velocity.length()]
	d.want.move = Vector2.ZERO
	exo.pile_hit.disconnect(see)
	print("DRIVE  %-9s wall at %.1f m (%s %s) hits%s%s" % [id, seen.distance, part.get("role", "?"), part.get("stuff", "?"), broke[1], line])
