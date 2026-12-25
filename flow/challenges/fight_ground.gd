class_name FightGround
extends RefCounted
## Where a fight is, as it was before the fight: the cars and things that stand there, and what the
## houses weigh. `put_back` makes it so again for another go, in an instant. What stood on its own
## feet and is broken now it can not mend: then it answers false, and the block is built again.

const MENDS := 4000.0                ## kg of wall and glass that may be missing.

var _area := Rect2()                 # x, z
var _cars: Array[Array] = []         # [kind, where, color, the car]
var _things: Array[Array] = []       # [kind, where, the thing]
var _houses: Array[Breakable] = []
var _stood := 0.0

static func of(area: Rect2, tree: SceneTree) -> FightGround:
	var g := FightGround.new()
	g._area = area
	for b in tree.get_nodes_in_group(&"loose"):
		if b is BigCar and g._inside(b):
			g._cars.append([b.kind, b.global_transform, b.color, b])
		elif b is CityThing and g._inside(b):
			g._things.append([b.kind, b.global_transform, b])
	for b: Variant in (Game.city.get(&"buildings") as Dictionary).values():
		if b is Breakable:
			g._houses.append(b)
	g._stood = g._standing()
	return g

func _inside(b: Node3D) -> bool:
	return _area.has_point(Vector2(b.global_position.x, b.global_position.z))

func _standing() -> float:
	var kg := 0.0
	for i in _houses.size():
		if is_instance_valid(_houses[i]):
			kg += _houses[i].stands_kg
	return kg

func whole() -> bool:
	var tower := (Game.city.get(&"buildings") as Dictionary).get(&"water_tower") as BigTower
	return absf(_standing() - _stood) < MENDS and (tower == null or not (tower.fallen or tower.burst))

func put_back() -> bool:
	if not whole():
		return false
	for w in Game.home().get_children():
		if w is PaverWalls or w is FirePatch:
			w.queue_free()
	for d in Wreck.live.duplicate():
		if is_instance_valid(d) and _inside(d):
			Wreck.retire(d)
	var stays := {}
	for c in _cars:
		if _in_place(c[3], c[1]) and (c[3] as BigCar).state == BigCar.FINE and (c[3] as BigCar)._dents.is_empty():
			stays[c[3]] = true
	for t in _things:
		if _in_place(t[2], t[1]):
			stays[t[2]] = true
	for b in Game.city.get_tree().get_nodes_in_group(&"loose"):
		if not stays.has(b) and _goes(b) and _inside(b):
			(b as RigidBody3D).collision_layer = 0          # so what comes in its place does not jump
			b.queue_free()
	for c in _cars:
		if not stays.has(c[3]):
			c[3] = BigCar.park(c[0], c[1], c[2])
			Game.city.add_child(c[3])
			(c[3] as BigCar).reset_physics_interpolation()
	for t in _things:
		if not stays.has(t[2]):
			t[2] = CityThings.put(t[0], t[1], Game.city)
			(t[2] as CityThing).reset_physics_interpolation()
	return true

## Cars, things and torn-off pieces go. What hangs on the crane or belongs to the train does not.
func _goes(b: Node) -> bool:
	return b is CityThing or (b is BigBody and not (b.get_parent() is BigCrane or b.get_parent() is BigTower or b.get_parent() is BigTrain))

func _in_place(b: Variant, at: Transform3D) -> bool:
	return is_instance_valid(b) and (b as Node3D).global_position.distance_to(at.origin) < 0.4 and (b as Node3D).global_basis.y.dot(at.basis.y) > 0.98
