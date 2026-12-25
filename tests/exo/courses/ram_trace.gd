extends Node
## The same ram as `ram`, tick by tick in numbers: what stops it?
var d: Node

func run() -> void:
	var exo: Exo = d.exo
	exo.respawn(Transform3D(Basis.looking_at(Vector3(0, 0, -1), Vector3.UP), Vector3(-6.5, 0.1, -5.8)))
	await d.ticks(20)
	d.want.pile = true
	await d.ticks(70)
	d.want.pile = false
	d.want.move = Vector2(0, 1)
	for i in 60:
		var was := exo.velocity.length()
		await d.ticks(1)
		var o := ""
		for k in exo.get_slide_collision_count():
			var c := exo.get_slide_collision(k)
			var t: Object = c.get_collider()
			o += " | %s n%s" % [("%.0fkg" % t.mass) if t is RigidBody3D else "wall", str(c.get_normal().snapped(Vector3.ONE * 0.1))]
		print("DRIVE %3d z %.2f y %.2f v %.1f (was %.1f) through %.2f plowed %d%s" % [i, exo.global_position.z, exo.global_position.y, exo.velocity.length(), was, exo.through, exo._plowed.size(), o])
