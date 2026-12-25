extends Node
## Two quick punches, the heavy third, and a ram into what it opened, on a real robot in the street.
##   --kind=hive_truck  --mash  (hammers instead)
var d: Node

## Somewhere on the square where a truck has room, and the suit 11 m south of it.
func _room() -> Vector3:
	var exo: Exo = d.exo
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(12.0, 4.0, 20.0)
	q.shape = b
	for p: Vector3 in d.city.call(&"street_points"):
		if absf(p.x) > 24.0 or p.z < 0.0 or p.z > 48.0:
			continue
		q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0.0, 2.7, 5.0))
		if exo.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return p
	return Vector3(0.0, 0.0, 24.0)

func run() -> void:
	var exo: Exo = d.exo
	var kind := StringName(str(Game.args.get("kind", "hive_truck")))
	var at := _room()
	exo.respawn(Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.2, 11.0)))
	await d.ticks(20)
	var r := Game.spawn(kind, at, at + Vector3.RIGHT * 10.0)
	if r.has_method(&"begin_nothing"):
		r.call(&"begin_nothing")                 # it only stands there: this is about the fist
	await d.ticks(60)
	var mid := func() -> Vector3: return r.call(&"center") if r.has_method(&"center") else r.global_position + Vector3.UP * 1.5
	var hull := func() -> float: return float(r.get(&"hull")) if is_instance_valid(r) else 0.0
	exo.pile_hit.connect(func(h: Hit) -> void: d.say("hit %s %.0f%s, hull %.0f, open %s" % [h.kind, h.amount, " IN THE OPENING" if h.in_opening else "", hull.call(), r.call(&"is_open")]))
	# Walk up to it, looking at it the whole time.
	d.want.move = Vector2(0, 1)
	for i in 240:
		d.look_at_point(mid.call())
		await d.ticks(1)
		var hit := exo.ray(exo.eye.eye_now(), exo.eye.eye_now() + exo.eye.forward() * 2.6, Layers.ROBOTS)
		if not hit.is_empty():
			break
	d.want.move = Vector2(0, 0.25)
	await d.ticks(4)
	await d.snap("before")
	var keep := func() -> void:
		if is_instance_valid(r):
			d.look_at_point(exo.eye.eye_now() + (mid.call() - exo.eye.eye_now()).normalized())
	if Game.args.has("mash"):
		for i in 14:
			keep.call()
			await d.tap(&"pile")
			await d.ticks(5)
			if i % 4 == 3:
				await d.snap("mash_%d" % i)
		return
	for round_n in 2:
		keep.call()
		await d.tap(&"pile")
		await d.ticks(5)
		if round_n == 0: await d.snap("one")
		await d.ticks(9)
		keep.call()
		await d.tap(&"pile")
		await d.ticks(5)
		if round_n == 0: await d.snap("two")
		# A step back: the third leaps in again.
		d.want.move = Vector2(0, -1)
		await d.until(func() -> bool: return exo.pile.now(), 60)
		await d.ticks(5)
		d.want.move = Vector2.ZERO
		keep.call()
		if round_n == 0: await d.snap("now")
		var hit := [false]
		exo.pile_hit.connect(func(_h: Hit) -> void: hit[0] = true, CONNECT_ONE_SHOT)
		await d.tap(&"pile")
		if round_n == 0: await d.snap("third")
		await d.until(func() -> bool: return hit[0], 40)
		await d.ticks(1)
		if round_n == 0: await d.snap("third_hits")
		d.want.move = Vector2(0, -1)
		await d.ticks(10)
		d.want.pile = true
		keep.call()
		await d.ticks(8)
		if round_n == 0: await d.snap("open")
		await d.ticks(20)
		d.want.move = Vector2.ZERO
		await d.ticks(32)
		keep.call()
		if round_n == 0: await d.snap("full")
		hit[0] = false
		exo.pile_hit.connect(func(_h: Hit) -> void: hit[0] = true, CONNECT_ONE_SHOT)
		d.want.pile = false
		await d.ticks(5)
		if round_n == 0: await d.snap("in")
		await d.until(func() -> bool: return hit[0], 60)
		await d.ticks(1)
		if round_n == 0: await d.snap("huge")
		await d.ticks(3)
		if round_n == 0: await d.snap("huge")
		await d.ticks(6)
		if round_n == 0: await d.snap("after")
		await d.ticks(20)
		if round_n == 0: await d.snap("after")
		await d.ticks(30)
