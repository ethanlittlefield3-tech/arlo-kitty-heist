extends Node
## The hook's cable seen from the arm that holds it.
var d: Node

func run() -> void:
	var exo: Exo = d.exo
	d.look_at_point(Vector3(20, 22, -40))
	d.want.move = Vector2(0, 1)
	await d.ticks(60)
	await d.tap(&"jump")
	await d.ticks(18)
	await d.tap(&"thrust")
	await d.ticks(8)
	d.look_at_point(Vector3(18, 26, -20))
	await d.ticks(4)
	d.want.grapple = true
	await d.until(func() -> bool: return exo.grapple.holding(), 40)
	await d.ticks(6)
	await d.snap("hooked")
	await d.turn(rad_to_deg(exo.eye.yaw) + 50.0, 8.0, 20)
	await d.ticks(20)
	await d.snap("swing")
	var c: Node3D = exo.arms.left.cable
	var v: MeshInstance3D = c.get(&"_view")
	print("DRIVE cable in %s, seen %s, tree %s, at %s, box %s, layers %d, a %s b %s, hook %s, mat %s" % [c.get_parent(), v.visible, v.is_visible_in_tree(), c.global_transform, v.custom_aabb, v.layers, v.get_instance_shader_parameter(&"end_a"), v.get_instance_shader_parameter(&"end_b"), exo.grapple.hook_at, v.get_active_material(0)])
