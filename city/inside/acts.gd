class_name InsideActs extends RefCounted
## What happens when a thing in a room breaks, beside falling apart: a server rack bites, a gas bottle
## blows, a tub floods the floor.

static func go(inside: CityInside, k: InsideKind, at: Vector3, dir: Vector3, v: Vector3, by: Node) -> void:
	match k.act:
		&"spark": Fx.hit(at, Vector3.UP, 1.4, &"metal")
		&"arc": _arc(inside, at, k.reach, by)
		&"bang": _later(inside, 0.18, func() -> void: Wreck.blast(at, k.reach, 135.0, 5600.0, by))
		&"burst": Fx.play(&"tank_burst", at, 0.8, dir); _knock(inside, at, k.reach, 2600.0, 30.0, by)
		&"gas": Fx.play(&"blast", at, 0.45, Vector3.UP); _knock(inside, at, k.reach, 1300.0, 38.0, by); _robots(inside, at, k.reach, func(r: Robot) -> void: if r.react: r.react.burn(4.0, by))
		&"boom": Fx.play(&"puck_push", at, 0.9, Vector3.UP); Fx.play(&"resonator_break", at, 0.8, dir); _knock(inside, at, k.reach, 3800.0, 24.0, by, 1.0)
		&"steam": Fx.play(&"steam", at, 1.0, Vector3.UP); _knock(inside, at, k.reach, 500.0, 10.0, by)
		&"flood": Fx.play(&"tank_burst", at, 0.9, dir); Fx.play(&"splash", at, 1.4, Vector3.UP); _knock(inside, at, k.reach, 2400.0, 14.0, by); _robots(inside, at, k.reach + 2.0, func(r: Robot) -> void: r.douse())
		&"water", &"slosh": Fx.play(&"splash", at, 0.7, Vector3.UP); _robots(inside, at, 3.6, func(r: Robot) -> void: r.douse())
		&"paint": Fx.play(&"splash", at, 0.5, Vector3.UP)
		&"dust": Fx.play(&"dust_fall", at + Vector3.UP, 0.8)
		&"dirt": Fx.play(&"dust_fall", at + Vector3.UP * 0.6, 0.3)
		&"papers": _spill(inside, &"bit_paper", at, v, 7, 3.0)
		&"cans": _spill(inside, &"bit_tin", at, v, 11, 4.0)
		&"balls": _spill(inside, &"bit_ball", at, v, 10, 6.0)
		&"strings": Fx.play(&"strings", at, 1.0, dir)

static func _later(inside: CityInside, secs: float, what: Callable) -> void:
	inside.get_tree().create_timer(secs, false).timeout.connect(what)

const PAINT: Array[Color] = [Color(0.62, 0.075, 0.045), Color(0.86, 0.52, 0.12), Color(0.07, 0.30, 0.32), Color(0.96, 0.90, 0.78), Color(0.06, 0.11, 0.24), Color(0.92, 0.28, 0.05)]

static func _spill(inside: CityInside, what: StringName, at: Vector3, v: Vector3, n: int, speed: float) -> void:
	for i in n:
		var d := Vector3(randf_range(-1, 1), randf_range(0.1, 1), randf_range(-1, 1)).normalized()
		inside.bit(what, Transform3D(Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, 0)), at + d * 0.3), v * 0.5 + d * speed * randf_range(0.5, 1.2), PAINT[i % PAINT.size()] if what == &"bit_ball" else Color.WHITE)

## Every robot within reach, once.
static func _near(inside: CityInside, at: Vector3, reach: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n in Phys.around(inside, at, reach, Layers.ROBOTS, 24):
		var r := Phys.robot_of(n)
		if r and not out.has(r): out.append(r)
	return out

static func _robots(inside: CityInside, at: Vector3, reach: float, what: Callable) -> void:
	for r in _near(inside, at, reach): if r is Robot: what.call(r)

## Lightning looks for the nearest steel, and runs on along cables and through what is wet. Ten racks
## in a row are not ten times that: a robot that has just had one is left alone.
static func _arc(inside: CityInside, at: Vector3, reach: float, by: Node) -> void:
	Fx.play(&"kite_zap", at, 1.3, Vector3.UP); Fx.hit(at, Vector3.UP, 2.0, &"metal")
	var tick := Engine.get_physics_frames()
	for r in _near(inside, at, reach):
		if tick - int(r.get_meta(&"inside_arc", -100)) < 40: continue
		r.set_meta(&"inside_arc", tick)
		if r is Robot: Elements.shock(r as Robot, 34.0, by, at)
		else: Hit.deal(r, Hit.make(Hit.SHOCK, 34.0, r.global_position + Vector3.UP, r.global_position - at, by, null, 0.0, 1.6))

## A shove for everything around, and some harm to robots.
static func _knock(inside: CityInside, at: Vector3, reach: float, push: float, amount: float, by: Node, stun := 0.0) -> void:
	var done: Array[Node] = []
	for n in Phys.around(inside, at, reach, Layers.ROBOTS | Layers.LOOSE | Layers.SHOTS, 40):
		var to := n.global_position - at; var near := clampf(1.0 - to.length() / (reach * 1.3), 0.2, 1.0); var d := (to.normalized() + Vector3.UP * 0.3).normalized()
		var r := Phys.receiver(n)
		if r and Phys.robot_of(n):
			if not done.has(r): done.append(r); Hit.deal(r, Hit.make(Hit.BLAST, amount * near, n.global_position, d, by, null, push * near, stun))
		elif Phys.movable(n): Phys.push(n, d * minf(push * near, Phys.mass(n) * 14.0), n.global_position)

## A fire extinguisher that lost its valve: 13 kilos with a jet.
static func jet(t: InsideThing, dt: float) -> void:
	t.burn -= dt
	var up := t.global_basis.y
	t.apply_central_force(up * 560.0 + Vector3.UP * 60.0)
	t.apply_torque(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 5.0)
	if t.burn <= 0.0: t.hush()
