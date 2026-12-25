extends Node3D
## The Landlord in a yard, for pictures: --do=slam|stomp|kick|volley|shake|kneel|die|strain|half|calm
## --in=<seconds until it does it> --exo=x,y,z

var r: Landlord


func _ready() -> void:
	var y: Node3D = (load("res://core/standins/yard.gd") as GDScript).new()
	add_child(y)
	var at := str(Game.args.get("exo", "0,0,-40")).split_floats(",")
	y.exo.global_position = Vector3(at[0], at[1], at[2])
	r = Game.spawn(&"landlord", Vector3.ZERO)
	r._rest = 99.0
	for i in int(float(Game.args.get("in", "1.0")) * 60.0):
		await get_tree().physics_frame
	var what := str(Game.args.get("do", "calm"))
	match what:
		"slam": r._start(Landlord.Do.SLAM)
		"stomp": r._start(Landlord.Do.STOMP)
		"kick":
			for i in 3:
				var car := BigCar.park([&"sedan", &"van", &"hatch"][i], Transform3D(Basis(Vector3.UP, 0.6 + i), Vector3(-5.5 + i * 6.0, 0.05, -8.5)), [Color.WHEAT, Color.GOLDENROD, Color.INDIAN_RED][i])
				add_child(car)
			await get_tree().physics_frame
			r._start(Landlord.Do.KICK)
		"volley": r._start(Landlord.Do.VOLLEY)
		"shake": r._start(Landlord.Do.SHAKE)
		"kneel": r.kneel()
		"die": r.die(null)
		"strain":
			for i in 3:
				r.supports[i].slid = 1.0
		"half":
			for i in 4:
				r.supports[i].slid = [0.3, 0.6, 0.95, 0.0][i]
		"two":
			for i in 2:
				r.supports[i * 2].slid = 1.0
