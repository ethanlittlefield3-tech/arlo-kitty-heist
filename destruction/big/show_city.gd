extends Node3D
## The real city with one big thing going wrong, for scripts/shot.sh:
## --do=crane, load, swing (the load flies past), slack (it is lifted), tower, flood, train, brake, skid, wreck; --from=350 starts the train that far along

func _ready() -> void:
	Game.arena = self
	add_child((load("res://city/city.tscn") as PackedScene).instantiate())
	for i in 20:
		await get_tree().physics_frame
	var crane := get_tree().get_first_node_in_group(&"crane") as BigCrane
	var tower := get_tree().get_first_node_in_group(&"water_tower") as BigTower
	var train := get_tree().get_first_node_in_group(&"train") as BigTrain
	train.auto = false
	match str(Game.args.get("do", "")):
		"crane": Hit.deal(crane.mast, Hit.make(Hit.SPIKE, 400.0, crane.global_transform * Vector3(1, 6, 0), Vector3.LEFT))
		"load": crane.drop()
		"swing": Phys.push(crane.hung, Vector3(0.3, 0, 1).normalized() * crane.hung.mass * 13.0, crane.hung.global_transform * crane.hung.center_of_mass)
		"slack": Phys.push(crane.hung, Vector3(0.1, 1, 0.1) * crane.hung.mass * 9.0, crane.hung.global_transform * crane.hung.center_of_mass)
		"tower": Hit.deal(tower.body, Hit.make(Hit.SPIKE, 400.0, tower.global_transform * Vector3(-5, 3, -5), Vector3.LEFT))
		"flood": Flood.start(Vector3(8, 2, 32), Vector3(-6, 0, -3))
		"train":
			train.call_now()
			await train.coming
			train.at = float(Game.args.get("from", "0"))
		"brake":
			train.call_now()
			await train.coming
			train.at = float(Game.args.get("from", "300"))
			for i in 30:
				await get_tree().physics_frame
			train._derail()
		"skid":
			var car := get_tree().get_nodes_in_group(&"car")[5] as BigCar
			car.sleeping = false
			car.global_transform = Transform3D(Basis(Vector3.BACK, PI) * Basis(Vector3.UP, 0.4), Vector3(8, 1.7, 32))
			car.let_go(Vector3(-15, 0, 0))
		"wreck":
			train.call_now()
			await train.coming
			train.at = float(Game.args.get("from", "300"))
			for i in 4:
				Wreck.blast(Vector3(44, 9, -30), 7.0, 900.0)
				for k in 12:
					await get_tree().physics_frame
