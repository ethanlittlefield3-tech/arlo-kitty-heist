extends TestCase
## Where the things in the rooms stand: on something, in nothing, and quietly.

var ins: CityInside

func run() -> void:
	var city: City = (load("res://city/city.tscn") as PackedScene).instantiate()
	add_child(city)
	await ticks(3)
	ins = CityInside.me
	check(ins != null and ins._bits_from > 3000, "The rooms are filled (%d things)" % (ins._bits_from if ins else 0))
	var most := int(Game.args.get("show", "12"))
	# ---- one at a time
	var air := PackedStringArray(); var wall := PackedStringArray()
	var space := get_world_3d().direct_space_state
	for i in ins._bits_from:
		var k := ins.kind[i]
		if ins.carrier[i] < 0 and not ins._held(i): air.append(_name(i))
		if k.ghost: continue
		for q in k.shapes:
			var s := PhysicsShapeQueryParameters3D.new(); s.shape = _less(q[0]); s.transform = ins.at[i] * (q[1] as Transform3D); s.collision_mask = Layers.WORLD | Layers.LOOSE
			var hit := space.intersect_shape(s, 1)
			if not hit.is_empty():
				var c := hit[0].collider as Node
				wall.append("%s in %s" % [_name(i), c.name]); break
	for t in air.slice(0, most): print("   in the air: ", t)
	for t in wall.slice(0, most * 3): print("   stands in something: ", t)
	check(air.is_empty(), "Everything stands on a floor, hangs on a wall or from a ceiling (%d do not)" % air.size())
	check(wall.is_empty(), "Nothing stands in a wall, a column, a stair or a car (%d do)" % wall.size())
	# ---- a storey at a time, all of it awake
	set_physics_process(false); ins.set_physics_process(false)
	var by := {}
	for i in ins._bits_from:
		if ins.kind[i].ghost: continue
		var h := ins.houses[ins.home[i]]; var key := "%s %d" % [h.id, floori((ins.at[i].origin.y - (6.4 if h.id == &"halden" else 0.0) + 0.4 + (-1.0 if ins.kind[i].hold == InsideKind.CEILING else 0.0)) / 4.6)]
		if not by.has(key): by[key] = []
		by[key].append(i)
	var moved := PackedStringArray(); var worst := 0.0
	for key: String in by:
		var was := {}
		for i: int in by[key]: ins.give_body(i)
		await ticks(2)
		for i: int in by[key]:
			var t := ins.body[i]
			if t and not t.freeze: was[i] = t.position; t.sleeping = false
		await ticks(45)
		for i: int in was:
			var t := ins.body[i]
			if t == null: moved.append("%s broke" % _name(i)); continue
			var d: Vector3 = t.position - was[i]; worst = maxf(worst, d.length())
			if d.length() > 0.12: moved.append("%s by %.2f m (%.2f %.2f %.2f)" % [_name(i), d.length(), d.x, d.y, d.z])
		for i: int in by[key]:
			var t := ins.body[i]
			if t: ins._part_from(t); ins._shelve(t); ins.state[i] = CityInside.REST
		await ticks(1)
	for t in moved.slice(0, most * 3): print("   moved: ", t)
	check(moved.is_empty(), "Everything lies still when something wakes it (%d move, the farthest %.2f m)" % [moved.size(), worst])

func _less(s: Shape3D) -> Shape3D:
	if s is BoxShape3D: var b := BoxShape3D.new(); b.size = ((s as BoxShape3D).size - Vector3.ONE * 0.08).max(Vector3.ONE * 0.02); return b
	if s is CylinderShape3D: var c := CylinderShape3D.new(); c.radius = maxf((s as CylinderShape3D).radius - 0.04, 0.02); c.height = maxf((s as CylinderShape3D).height - 0.08, 0.02); return c
	if s is SphereShape3D: var o := SphereShape3D.new(); o.radius = maxf((s as SphereShape3D).radius - 0.04, 0.02); return o
	return s

func _name(i: int) -> String:
	var h := ins.houses[ins.home[i]]; var p: Vector3 = CityFrame.made[h.id].p.xf.affine_inverse() * ins.at[i].origin
	return "%s in %s at (%.1f, %.1f, %.1f)" % [ins.kind[i].id, h.id, p.x, p.y, p.z]
