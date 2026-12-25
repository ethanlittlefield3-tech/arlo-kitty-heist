class_name ReactCase
extends GadgetBench
## The gadgets' yard with a robot in it that carries its reactions.


## `at` is where its feet are.
func walker(at: Vector3, kg := 8000.0, looks := Vector3.INF) -> ReactWalker:
	var r := ReactWalker.new()
	r.kg = kg
	r.position = at
	y.add_child(r)
	if looks.is_finite():
		var to := Vector3(looks.x, at.y, looks.z)
		r.look_at(to, Vector3.UP)
		for p in r.parts:
			p.snap(r.global_transform * r._rest_of(p))
	return r


func link(a: Vector3, b: Vector3) -> void:
	look(a)
	await tap(&"tether")
	await ticks(30)
	look(b)
	await tap(&"tether")
	await ticks(20)


## Waits until `yes` holds, `most` ticks at most. The ticks it took, -1 when it never did.
func until(yes: Callable, most: int) -> int:
	for i in most:
		if yes.call():
			return i
		await ticks(1)
	return -1


## One of the robots of the air, high over the yard.
func flyer(kind: StringName, at: Vector3) -> Flyer:
	var f := Game.spawn(kind, at) as Flyer
	await ticks(20)
	return f


## The lowest and the highest it gets in that many ticks.
func heights(r: Robot, n: int) -> Vector2:
	var out := Vector2(INF, -INF)
	for i in n:
		if not is_instance_valid(r) or r.dead:
			break
		out = Vector2(minf(out.x, r.center().y), maxf(out.y, r.center().y))
		await ticks(1)
	return out
