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
