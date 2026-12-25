extends Node3D
## A look at every car, for scripts/shot.sh: new, and with --rip everything that comes off held
## beside it (--dent: after a blow). --burnt: the back row has blown up.
## --dust=0.7: a house came down beside them.
## --flat: a roller went over the back row, and is on its way over the front one.
func _ready() -> void:
	var y: Node3D = (load("res://core/standins/yard.gd") as GDScript).new()
	y.set(&"with_exo", false)
	add_child(y)
	var x := -9.0
	var rip := Game.args.has("rip")
	for i in CarLook.KINDS.size():
		var c := BigCar.park(CarLook.KINDS[i], Transform3D(Basis(Vector3.UP, 0.5), Vector3(x, 0, 0)), CarLook.COLORS[(i * 3 + 4) % CarLook.COLORS.size()])
		add_child(c)
		var d := BigCar.park(CarLook.KINDS[i], Transform3D(Basis(Vector3.UP, PI + 0.5), Vector3(x, 0, 9)), CarLook.COLORS[(i * 3 + 1) % CarLook.COLORS.size()])
		add_child(d)
		if rip:
			await get_tree().physics_frame
			for car: BigCar in [c, d]:
				if Game.args.has("dent"):
					Hit.deal(car, Hit.make(Hit.PILE, 70.0, car.global_transform * Vector3(-1.0, 0.8, 0.0), car.global_basis.x))
				for s in car.rip_spots():
					var b := car.rip_off(s.id)
					b.freeze = true
					var turn := Basis.IDENTITY
					if String(s.id).begins_with("door"):
						turn = Basis(Vector3.UP, 0.9 * signf(s.at.x) if car == c else -2.0 * signf(s.at.x))
					elif String(s.id).begins_with("busdoor"):
						turn = Basis(Vector3.UP, 1.1)
					elif s.id == &"rollerdoor" or s.id == &"tailgate":
						turn = Basis(Vector3.UP, 0.7)
					elif s.id == &"hood":
						turn = Basis(Vector3.RIGHT, 0.9)
					b.global_transform = Transform3D(b.global_basis * turn, b.global_position + car.global_basis * ((s.out as Vector3) * 1.0))
				car.freeze = true
		x += (3.0 + 0.55 * i) * (1.7 if rip else 1.0)
	if Game.args.has("flat"):
		var back := get_tree().get_nodes_in_group(&"car").filter(func(n: Node3D) -> bool: return n.position.z > 4.0)
		var front := get_tree().get_nodes_in_group(&"car").filter(func(n: Node3D) -> bool: return n.position.z < 4.0)
		await get_tree().physics_frame
		for c: BigCar in back:
			c.flatten(c.global_transform * Vector3(0, 1, -3), c.global_basis.z)
		for i in 40:
			await get_tree().physics_frame
		for c: BigCar in front:
			c.flatten(c.global_transform * Vector3(0, 1, -3), c.global_basis.z)
			c.set_physics_process(false)
			c._whole.set_instance_shader_parameter(&"roll", Vector4(c._way.x, c._way.y, c._way.z, 0.2))
	if Game.args.has("dust"):
		for c: BigCar in get_tree().get_nodes_in_group(&"car"):
			c.dust(float(Game.args.dust))
	if Game.args.has("burnt"):
		await get_tree().physics_frame
		for c: BigCar in get_tree().get_nodes_in_group(&"car"):
			if c.position.z > 4.0:
				Hit.deal(c, Hit.make(Hit.PILE, 900.0, c.global_transform * Vector3(-1.0, 0.8, 0.0), c.global_basis.x))
