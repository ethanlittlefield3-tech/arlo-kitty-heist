extends GadgetReal
## The gadgets on the crane and on the water tower.

var c: BigCrane


func run() -> void:
	await _load_on_the_hook()
	await _load_carried_off()
	await _fork_on_the_mast()
	await _fork_on_a_leg()
	await all_done()


func _mid() -> Vector3:
	return c.hung.global_transform * c.hung.center_of_mass


func _crane(back := 16.0) -> void:
	await start(Vector3(-21, 0, 30))
	c = BigThings.make(CityPlans.get_plan(&"crane"), place) as BigCrane
	c.motor = false
	await ticks(60)
	exo.global_position = Vector3(_mid().x, 0.05, _mid().z + back)
	exo.velocity = Vector3.ZERO
	await ticks(5)


func _bot(at: Vector3) -> Robot:
	var r := (load("res://tests/gadgets/bench_robot.gd") as GDScript).new() as Robot
	r.position = at
	place.add_child(r)
	return r


## The load on the crane is a wrecking ball that is always there: the hook draws it down and back,
## let go it swings, and the crane winds it up again.
func _load_on_the_hook() -> void:
	await _crane()
	var up := _mid()
	for turn in 2:
		var r := _bot(Vector3(up.x, 0.1, up.z - 14.0))
		await ticks(20)
		look(_mid())
		press(&"grapple")
		await ticks(70)
		var far := _mid().distance_to(exo.global_position)
		check(belt.haul.is_active() and far < 12.0, "Hooked, the crane's load comes to you (%.0f m away)" % far)
		check(not c.rope.cut, "and the crane's cable gives, it does not break")
		look(GadgetKit.middle(r))
		await ticks(40)
		press(&"grapple", false)
		var hull := r.hull
		var fast := 0.0
		for i in 90:
			await ticks(1)
			fast = maxf(fast, c.hung.linear_velocity.length())
		check(not is_instance_valid(r) or r.dead or r.hull < hull - 60.0, "Let go, it swings through a robot (%.0f m/s)" % fast)
		check(not c.rope.cut, "still on the crane")
		if is_instance_valid(r):
			r.queue_free()
		var t := 0
		while _mid().y < up.y - 1.0 and t < 1500 or t < 200:
			await ticks(1)
			t += 1
		check(_mid().y > up.y - 1.5, "The crane winds it up again (%.1f m high after %.0f s)" % [_mid().y, t / 60.0])
		exo.global_position = Vector3(_mid().x, 0.05, _mid().z + 16.0)
		exo.velocity = Vector3.ZERO
		await ticks(5)


## Carried further than the crane has cable for, it is yours.
func _load_carried_off() -> void:
	await _crane()
	look(_mid())
	press(&"grapple")
	await ticks(70)
	var t := 0
	while not c.rope.cut and t < 700:
		want.move = Vector2(0, 1)
		await ticks(1)
		t += 1
	want.move = Vector2.ZERO
	var out := Vector2(exo.global_position.x - _mid().x, exo.global_position.z - _mid().z).length()
	check(c.rope.cut, "Carried off far enough, the load comes off the crane")
	await ticks(60)
	check(belt.haul.is_active() and _mid().distance_to(exo.global_position) < 14.0, "and hangs on your own cable (%.0f m)" % _mid().distance_to(exo.global_position))
	press(&"grapple", false)
	await ticks(5)


func _fork_on_the_mast() -> void:
	await _crane()
	exo.global_position = Vector3(-60, 0.05, 48)
	await ticks(5)
	look(Vector3(-60, 8.0, 34))
	await click(&"resonator")
	var t := 0
	while c.falling == null and t < 400:
		await ticks(1)
		t += 1
	check(c.falling != null, "One fork on its mast brings the crane down (%.1f s)" % (t / 60.0))


func _fork_on_a_leg() -> void:
	await start(Vector3(23, 0, 64))
	var w := BigThings.make(CityPlans.get_plan(&"water_tower"), place) as BigTower
	await ticks(30)
	var tank := _tank(w)
	var high := tank.world(tank.middle()).y
	look(Vector3(27.7, 4.0, 51.7))
	await click(&"resonator")
	await ticks(520)
	var now := _tank(w)
	check(now == null or now.world(now.middle()).y < high - 5.0, "One fork on a leg brings the water tower down")


func _tank(w: BigTower) -> BigPart:
	for ch in w.get_children():
		if ch is BigBody:
			var p := (ch as BigBody).part_tagged(&"tank")
			if p:
				return p
	return null
