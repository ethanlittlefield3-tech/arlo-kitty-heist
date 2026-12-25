class_name BigThings
extends RefCounted
## Makes the big things of the block live. The city calls this for the plans it has of them:
##
##   BigThings.make(plan, parent)         crane or water tower, from the city's plan
##   BigThings.cars(CityPlans.cars(), parent)     [{kind, xf, tint}]
##   BigThings.train(CityPlans.rail(), parent)    a train now and then

const MINE: Array[StringName] = [&"crane", &"water_tower"]


static func make(plan: CityPlan, parent: Node3D) -> Node3D:
	var n: Node3D = null
	match plan.id:
		&"crane": n = BigCrane.from(plan)
		&"water_tower": n = BigTower.from(plan)
	if n:
		n.name = String(plan.id).to_pascal_case()
		parent.add_child(n)
	return n


static func cars(places: Array, parent: Node3D) -> Array[BigCar]:
	var out: Array[BigCar] = []
	for p: Dictionary in places:
		CarParts.warm(p.get("kind", &"sedan"))
		var c := BigCar.park(p.get("kind", &"sedan"), p.xf, p.get("tint", Color.WHITE))
		parent.add_child(c)
		out.append(c)
	return out


static func train(line: Curve3D, parent: Node3D) -> BigTrain:
	var t := BigTrain.new()
	t.line = line
	t.name = &"Train"
	# Drawn now, while the game loads, and not when the first one comes.
	for kind in BigTrain.MAKE_UP:
		BigBody.make(TrainLook.parts(kind), true, &"", kind).free()
	parent.add_child(t)
	return t


## The city's parts as mine: same numbers, bolted to what carries them.
static func parts_of(plan: CityPlan) -> Array[BigPart]:
	var out: Array[BigPart] = []
	for i in plan.parts.size():
		var c := plan.parts[i]
		var k := CityKit.piece(c.piece)
		var p := BigPart.make(i, c.tag, k.mesh, c.xf, k.mass, k.hp)
		p.box_xf.assign(k.box_xf)
		p.box_size = k.box_size.duplicate()
		p.grounded = c.on.is_empty()
		p.tint = c.tint
		out.append(p)
	for i in plan.parts.size():
		for o in plan.parts[i].on:
			out[i].link(out[o])
	return out
