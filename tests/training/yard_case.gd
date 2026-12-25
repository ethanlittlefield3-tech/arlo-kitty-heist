class_name YardCase
extends HandsCase
## The scrap yard on flat ground, with the real exo and the real buttons in it.

var ground: Yard

## The exo stands at `at` (y is the yard's own floor) and looks at `to`.
func enter(at: Vector3, to: Vector3) -> void:
	await start(Vector3(at.x, Yard.FLOOR + 0.05, at.z))
	box(Vector3(0, Yard.FLOOR - 0.5, -93), Vector3(120, 1.0, 90))
	ground = Yard.new()
	place.add_child(ground)
	exo.no_harm = true
	exo.global_position = Vector3(at.x, Yard.FLOOR + 0.05, at.z)
	exo.reset_physics_interpolation()
	await ticks(30)
	aim_at(to)
	await ticks(4)

## Waits until it is so, `most` seconds at the longest.
func until(what: Callable, most: float) -> bool:
	for i in int(most * 60.0):
		if what.call():
			return true
		await get_tree().physics_frame
	return what.call()

func belt() -> GadgetBelt:
	return exo.belt as GadgetBelt

## Turns the eye there as a player does, over some ticks.
func turn_to(p: Vector3, n: int) -> void:
	var yaw := exo.eye.yaw
	var pitch := exo.eye.pitch
	aim_at(p)
	var by := wrapf(exo.eye.yaw - yaw, -PI, PI)
	var to := exo.eye.pitch
	for i in n:
		var k := smoothstep(0.0, 1.0, (i + 1.0) / n)
		exo.eye.yaw = yaw + by * k
		exo.eye.pitch = lerpf(pitch, to, k)
		await get_tree().physics_frame
