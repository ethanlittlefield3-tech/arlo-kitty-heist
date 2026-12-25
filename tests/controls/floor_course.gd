extends Node
## Does the suit know that it stands, everywhere on the street, after a jump?
var d: Node
var exo: Exo

func run() -> void:
	exo = d.exo
	await d.ticks(20)
	for spot: StringName in [&"warmup_1", &"warmup_2", &"warmup_3", &"warmup_4", &"ground_1", &"ground_2", &"ground_3", &"ground_4", &"ground_5", &"ground_6"]:
		exo.respawn(d.city.call(&"spawn_point", spot))
		await d.ticks(30)
		var before := exo.on_foot
		await d.tap(&"jump")
		await d.ticks(110)
		var cols := []
		for i in exo.get_slide_collision_count():
			var c := exo.get_slide_collision(i)
			cols.append("%s n %s" % [(c.get_collider() as Node).name, c.get_normal().snapped(Vector3.ONE * 0.01)])
		d.say("%s: stood %s, after a jump %s, y %.3f, vy %.3f, floor %s, wall %s, ceiling %s, touches %s" % [spot, before, exo.on_foot, exo.global_position.y, exo.velocity.y, exo.is_on_floor(), exo.is_on_wall(), exo.is_on_ceiling(), cols])
