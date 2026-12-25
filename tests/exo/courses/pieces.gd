extends Node
## Lists the city's pieces: what they are made of, how much they take, how many of them there are.
var d: Node

func run() -> void:
	var count := {}
	var roles := {}
	for plan in CityPlans.all():
		for p in plan.parts:
			count[p.piece] = count.get(p.piece, 0) + 1
			roles[p.piece] = p.role
	for p: CityPiece in CityKit.all():
		if not count.has(p.id): continue
		var s := Vector3.ZERO
		for b in p.box_size: s = s.max(b)
		print("DRIVE  %-22s %4d x role %d %-9s hp %4.0f kg %6.0f cut %s boxes %d biggest %s" % [p.id, count[p.id], roles[p.id], p.stuff, p.hp, p.mass, str(p.cut), p.box_size.size(), str(s.snapped(Vector3.ONE * 0.01))])
	await get_tree().physics_frame
