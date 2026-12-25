extends Node3D
## The real city with one big thing going wrong, for scripts/shot.sh:
## --do=crane, load, tower, train, wreck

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
		"tower": Hit.deal(tower.body, Hit.make(Hit.SPIKE, 400.0, tower.global_transform * Vector3(-5, 3, -5), Vector3.LEFT))
		"train": train.call_now()
		"wreck":
			train.call_now()
			await get_tree().create_timer(8.0, true, true).timeout
			for i in 4:
				Wreck.blast(Vector3(44, 9, -30), 7.0, 900.0)
				await get_tree().create_timer(0.3, true, true).timeout
