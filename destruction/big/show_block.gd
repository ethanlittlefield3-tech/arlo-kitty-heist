extends Node3D
## The crane, the tower, the cars and the train on an empty yard, for scripts/shot.sh and for
## trying things: --do=tower, crane, load, flood
func _ready() -> void:
	var y: Node3D = (load("res://core/standins/yard.gd") as GDScript).new()
	y.set(&"with_exo", false)
	add_child(y)
	var crane := BigThings.make(CityPlans.get_plan(&"crane"), self) as BigCrane
	var tower := BigThings.make(CityPlans.get_plan(&"water_tower"), self) as BigTower
	var x := -14.0
	if Game.args.has("wagons"):
		for i in TrainLook.KINDS.size():
			var b := BigBody.make(TrainLook.parts(TrainLook.KINDS[i]), true)
			b.position = Vector3(x, 0, 60)
			b.rotation.y = -0.6
			x += 7.0
			add_child(b)
	await get_tree().create_timer(0.3, true, true).timeout
	match str(Game.args.get("do", "")):
		"tower": _hit(tower.body, tower.global_transform * Vector3(-5, 3, 5), 400.0, Vector3.RIGHT)
		"tank": _hit(tower.body, tower.global_transform * Vector3(-6, 22, 0), 1000.0, Vector3.RIGHT)
		"crane": _hit(crane.mast, crane.global_transform * Vector3(0, 6, 1.1), 500.0, Vector3(0.3, 0, -1))
		"load": crane.drop()
		"rail":
			var t := BigThings.train(CityPlans.rail(), self)
			t.call_now()
		"flood": Flood.start(Vector3(0, 2, 20), Vector3(6, 0, 0))

func _hit(b: BigBody, at: Vector3, points: float, dir: Vector3) -> void:
	print("hit: ", b.name, " ", b.part_near(at).tag, " got ", Hit.deal(b, Hit.make(Hit.SPIKE, points, at, dir)))
