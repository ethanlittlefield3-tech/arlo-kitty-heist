class_name City extends Node3D
## The block: ground, buildings, rail, light, sky, force field. Sets itself as Game.city.

@export var still := false             ## true: buildings that only stand there (for looking)

const SPAWNS := {                      # name: [place, looks towards]
	&"start": [Vector3(72.5, 23.4, -72.0), Vector3(-60, 40, 30)],
	&"warmup_1": [Vector3(44, 0.1, -58), Vector3(0, 10, -30)],
	&"warmup_2": [Vector3(27, 0.1, -20), Vector3(0, 10, 25)],
	&"warmup_3": [Vector3(-26, 0.1, -12), Vector3(-83, 20, 30)],
	&"warmup_4": [Vector3(-44, 0.1, 10), Vector3(-83, 10, 30)],
	&"ground_1": [Vector3(44, 0.1, -10), Vector3(0, 0, 25)],
	&"ground_2": [Vector3(44, 0.1, 68), Vector3(0, 0, 25)],
	&"ground_3": [Vector3(-44, 0.1, 68), Vector3(0, 0, 25)],
	&"ground_4": [Vector3(-44, 0.1, -55), Vector3(0, 0, 25)],
	&"ground_5": [Vector3(0, 0.1, -55), Vector3(40, 0, -55)],
	&"ground_6": [Vector3(-105, 0.1, 0), Vector3(0, 0, 0)],
	&"air_1": [Vector3(0, 38, 25), Vector3(60, 20, -60)],
	&"air_2": [Vector3(-44, 30, -20), Vector3(0, 10, 25)],
	&"air_3": [Vector3(44, 34, -30), Vector3(0, 10, 25)],
	&"air_4": [Vector3(-20, 26, 72), Vector3(0, 10, 25)],
	&"air_5": [Vector3(30, 46, 80), Vector3(0, 10, 25)],
	&"air_6": [Vector3(-90, 52, -30), Vector3(0, 10, 25)],
	&"boss": [Vector3(-6, 0.1, 22), Vector3(44, 0, -10)],
}

var buildings := {}                    ## plan id -> the node that stands there

func _enter_tree() -> void:
	Game.city = self

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	add_child(CitySky.new())
	add_child(CityGround.new())
	for plan in CityPlans.all():
		buildings[plan.id] = _stand(plan)
	if not still:
		_cars()
		BigThings.train(CityPlans.rail(), self)
		CityThings.place(self)
	print("City up in %d ms, %d pieces, %d parts" % [Time.get_ticks_msec() - t0, CityKit.all().size(), CityPlans.all().reduce(func(a: int, p: CityPlan) -> int: return a + p.parts.size(), 0)])

func _stand(plan: CityPlan) -> Node3D:
	if not still:
		if plan.id in BigThings.MINE: return BigThings.make(plan, self)
		for path in ["res://destruction/breakable.gd"]:
			if ResourceLoader.exists(path): return (load(path) as GDScript).call(&"build", plan, self)
	return CityPreview.build(plan, self)

## Parked cars: loose from the start. The big-things code makes them; without it they are plain blocks.
func _cars() -> void:
	var root := Node3D.new(); root.name = &"Cars"; add_child(root)
	var path := "res://destruction/big/car.gd"
	for c in CityPlans.cars():
		var at: Transform3D = c.xf
		if ResourceLoader.exists(path): root.add_child((load(path) as GDScript).call(&"park", c.kind, at, c.tint), true)
		else: root.add_child(_block_car(c.kind, at, c.tint), true)

func _block_car(kind: StringName, at: Transform3D, tint: Color) -> RigidBody3D:
	var s: Vector3 = {&"van": Vector3(2.0, 2.2, 5.2), &"truck": Vector3(2.5, 3.0, 7.5), &"bus": Vector3(2.55, 3.1, 11.5), &"pickup": Vector3(2.0, 1.8, 5.4)}.get(kind, Vector3(1.85, 1.45, 4.5))
	var b := RigidBody3D.new(); b.mass = s.x * s.y * s.z * 120.0; b.transform = at; b.add_to_group(&"car")
	var o := b.create_shape_owner(b); var box := BoxShape3D.new(); box.size = s; b.shape_owner_set_transform(o, Transform3D(Basis.IDENTITY, Vector3(0, s.y / 2 + 0.02, 0))); b.shape_owner_add_shape(o, box)
	var m := CityMesher.new(); m.mat(&"metal", tint).box(Vector3(0, s.y * 0.38, 0), Vector3(s.x, s.y * 0.5, s.z), 0.1).box(Vector3(0, s.y * 0.8, s.z * 0.06), Vector3(s.x * 0.86, s.y * 0.4, s.z * 0.55), 0.12)
	m.mat(&"metal", CityKit.DARK)
	for x in [-1.0, 1.0]: for z in [-1.0, 1.0]: m.tube(Vector3(x * s.x * 0.40, 0.34, z * s.z * 0.32), Vector3(x * s.x * 0.51, 0.34, z * s.z * 0.32), 0.34, 0.34, 12)
	var mi := MeshInstance3D.new(); mi.mesh = m.mesh(); mi.set_instance_shader_parameter(&"own_space", 1.0); b.add_child(mi)
	b.sleeping = true; Wreck.adopt(b, &"metal"); b.add_to_group(&"car")
	return b

func spawn_point(which: StringName) -> Transform3D:
	var s: Array = SPAWNS.get(which, SPAWNS[&"start"])
	var at: Vector3 = s[0]; var to: Vector3 = s[1]; to.y = at.y
	return Transform3D(Basis.IDENTITY, at).looking_at(to, Vector3.UP)

## Points along the streets, about 12 m apart, for patrols and hunting.
func street_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for x in range(-108, 109, 12):
		for z in [-55.0, 69.0]: out.append(Vector3(x, 0, z))
		if absf(x) > 26: out.append(Vector3(x, 0, -21.0 if x > 0 else -14.0))
	for z in range(-102, 103, 12):
		for x in [-44.0, 44.0]: out.append(Vector3(x, 0, z))
	for x in range(-24, 25, 12):
		for z in range(0, 50, 12): out.append(Vector3(x, 0, z))
	return out
