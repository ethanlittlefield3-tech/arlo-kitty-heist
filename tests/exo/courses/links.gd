extends Node
## Chains of moves on the real buildings: how long from one to the next, and where they end.
var d: Node

func run() -> void:
	var only := str(Game.args.get("part", ""))
	for part: String in ["hook_ram", "out", "kick_hook", "slam_catch", "roof"]:
		if only == "" or only == part:
			await call(part)

func _stand(at: Vector3, to: Vector3) -> void:
	var exo: Exo = d.exo
	d.want.grapple = false
	d.want.pile = false
	d.want.plate = false
	d.want.move = Vector2.ZERO
	exo.respawn(Transform3D(Basis.looking_at((to - at) * Vector3(1, 0, 1), Vector3.UP), at))
	await d.ticks(24)
	d.look_at_point(to)
	await d.ticks(4)

## From the street up to the third floor of Halden and straight in.
func hook_ram() -> void:
	var exo: Exo = d.exo
	var plan: CityPlan = CityPlans.get_plan(&"halden")
	var mid: Vector3 = plan.xf * plan.bounds.get_center()
	for side: float in ([-1.0] if DisplayServer.get_name() != "headless" else [-1.0, 1.0]):
		var face := mid + (plan.xf.basis * Vector3(plan.bounds.size.x * 0.5 * side, 0, 0))
		var out := (plan.xf.basis * Vector3(side, 0, 0)).normalized()
		var from := Vector3(face.x, 0.3, face.z) + out * 24.0
		await _stand(from, Vector3(face.x, 11.0, face.z))
		d.say("hook_ram: at Halden, side %d" % side)
		await d.snap("street")
		d.want.grapple = true
		var bit: int = await d.until(func() -> bool: return exo.grapple.holding(), 60)
		d.want.pile = true
		d.want.move = Vector2(0, 1)
		d.say("bit after %d" % bit)
		var near: int = await d.until(func() -> bool:
			var see := exo.aim(8.0)
			return not see.is_empty(), 90)
		d.say("near after %d" % near)
		await d.snap("near")
		d.want.pile = false
		d.want.grapple = false
		await d.ticks(12)
		d.say("rammed")
		await d.snap("ram")
		await d.ticks(20)
		d.say("then")
		await d.snap("in")
		await d.ticks(50)
		d.say("a second later, %.1f m in" % (-(exo.global_position - face).dot(out)))
		await d.snap("inside")

## Inside the Exchange's upper floor: ram out through the wall into the air, thrust, hook on.
func out() -> void:
	var exo: Exo = d.exo
	var plan: CityPlan = CityPlans.get_plan(&"exchange")
	var mid: Vector3 = plan.xf * plan.bounds.get_center()
	await _stand(Vector3(mid.x, 16.0, mid.z), Vector3(mid.x, 17.0, mid.z + 40.0))
	d.say("out: inside")
	await d.snap("room")
	d.want.pile = true
	d.want.move = Vector2(0, 1)
	await d.ticks(66)
	d.want.pile = false
	await d.ticks(40)
	d.say("rammed")
	await d.snap("ram")
	d.want.pile = true
	await d.ticks(66)
	d.want.pile = false
	await d.ticks(20)
	d.say("rammed again")
	await d.snap("ram")
	await d.tap(&"thrust")
	await d.ticks(20)
	d.say("thrust")
	await d.snap("air")

func kick_hook() -> void:
	pass

func slam_catch() -> void:
	pass

func roof() -> void:
	pass
