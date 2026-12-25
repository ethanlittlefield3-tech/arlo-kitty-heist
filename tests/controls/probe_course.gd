extends "res://tests/controls/city_course.gd"
## A closer look at one thing: the hook on a wall from the ground, and walking with what came out.

func run() -> void:
	exo = d.exo
	exo.brain = Callable()
	mark = AimMark.new()
	add_child(mark)
	await d.ticks(30)
	for i in 24:
		d.look(rad_to_deg(exo.eye.yaw) + 15.0, 24.0)
		await d.ticks(5)
		if exo.hands.mark.hook == &"go":
			break
	d.say("aiming at %s" % what_is(exo.grapple.can_hit))
	Input.action_press(&"grapple")
	for i in 34:
		await d.ticks(1)
		var cols := []
		for j in exo.get_slide_collision_count():
			var c := exo.get_slide_collision(j)
			cols.append("%s n %s depth %.4f" % [(c.get_collider() as Node).name, c.get_normal().snapped(Vector3.ONE * 0.01), c.get_depth()])
		d.say("  tick %d state %d foot %s y %.5f vy %.4f last %s floor %s wall %s ceil %s snap %.2f %s" % [i, exo.grapple.state, exo.on_foot, exo.global_position.y, exo.velocity.y, exo.get_last_motion(), exo.is_on_floor(), exo.is_on_wall(), exo.is_on_ceiling(), exo.floor_snap_length, cols])
	for i in 2:
		if i == 12:
			Input.action_press(&"move_back")
		await d.ticks(6)
		var h: Object = exo.belt.haul
		var g: Grip = exo.grapple.grip
		var on_it: Variant = g.body if g else null
		d.say("  .. floor %s, no_snap %.2f, state %d, foot %s, y %.2f, v %s, pull %s N, piece %.0f kg at %s" % [exo.is_on_floor(), exo._no_snap, exo.grapple.state, exo.on_foot, exo.global_position.y, exo.velocity.snapped(Vector3.ONE * 0.1), (h.get(&"pull_on_exo") as Vector3).snapped(Vector3.ONE * 100.0), Phys.mass(on_it) if is_instance_valid(on_it) else 0.0, (on_it as Node3D).global_position.snapped(Vector3.ONE * 0.1) if is_instance_valid(on_it) else "-"])
	Input.action_release(&"move_back")
	Input.action_release(&"grapple")
