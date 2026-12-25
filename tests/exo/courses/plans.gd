extends Node
## Lists the buildings: where they stand and how big they are.
var d: Node

func run() -> void:
	for id in d.city.buildings:
		var b: Node3D = d.city.buildings[id]
		var box := AABB()
		var first := true
		for c in b.find_children("*", "CollisionShape3D", true, false):
			var p: Vector3 = (c as Node3D).global_position
			if first: box = AABB(p, Vector3.ZERO); first = false
			else: box = box.expand(p)
		for c in b.find_children("*", "StaticBody3D", true, false):
			for o in (c as CollisionObject3D).get_shape_owners():
				var p: Vector3 = (c as Node3D).global_transform * (c as CollisionObject3D).shape_owner_get_transform(o).origin
				if first: box = AABB(p, Vector3.ZERO); first = false
				else: box = box.expand(p)
		print("DRIVE  %-12s %s from %s to %s" % [id, b.get_class(), str(box.position.snapped(Vector3.ONE * 0.1)), str(box.end.snapped(Vector3.ONE * 0.1))])
	await get_tree().physics_frame
