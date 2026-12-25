class_name InsideActs extends RefCounted
## What happens when a thing in a room breaks, beside falling apart: a server rack bites, a gas bottle
## blows, a tub floods the floor.

static func go(inside: CityInside, k: InsideKind, at: Vector3, dir: Vector3, v: Vector3, by: Node) -> void:
	match k.act:
		&"spark": Fx.hit(at, Vector3.UP, 1.4, &"metal")
		&"arc": _arc(inside, at, k.reach, by)
		&"bang": _later(inside, 0.18, func() -> void: Wreck.blast(at, k.reach, 135.0, 5600.0, by))
		&"burst": Fx.play(&"tank_burst", at, 0.8, dir); _knock(inside, at, k.reach, 2600.0, 30.0, by)
		&"gas": Fx.play(&"blast", at, 0.45, Vector3.UP); _knock(inside, at, k.reach, 1300.0, 38.0, by)
		&"steam": Fx.play(&"steam", at, 1.0, Vector3.UP); _knock(inside, at, k.reach, 500.0, 10.0, by)
		&"flood": Fx.play(&"tank_burst", at, 0.9, dir); Fx.play(&"splash", at, 1.4, Vector3.UP); _knock(inside, at, k.reach, 2400.0, 14.0, by)
		&"water", &"slosh": Fx.play(&"splash", at, 0.7, Vector3.UP)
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

## Lightning looks for the nearest steel: every robot in reach stops for a while.
static func _arc(inside: CityInside, at: Vector3, reach: float, by: Node) -> void:
	Fx.play(&"kite_zap", at, 1.3, Vector3.UP); Fx.hit(at, Vector3.UP, 2.0, &"metal")
	for n in Phys.around(inside, at, reach, Layers.ROBOTS, 12):
		var r := Phys.robot_of(n)
		if r and not r.has_meta(&"inside_arc") or r and int(r.get_meta(&"inside_arc")) < Engine.get_physics_frames() - 30:
			r.set_meta(&"inside_arc", Engine.get_physics_frames())
			Hit.deal(r, Hit.make(Hit.SHOCK, 45.0, n.global_position, n.global_position - at, by, null, 0.0, 2.2))
			if r.has_method(&"stun"): r.call(&"stun", 2.2)
			Fx.play(&"kite_zap", n.global_position + Vector3.UP, 0.8, Vector3.UP)

## A shove for everything around, and some harm to robots.
static func _knock(inside: CityInside, at: Vector3, reach: float, push: float, amount: float, by: Node) -> void:
	var done: Array[Node] = []
	for n in Phys.around(inside, at, reach, Layers.ROBOTS | Layers.LOOSE | Layers.SHOTS, 40):
		var to := n.global_position - at; var near := clampf(1.0 - to.length() / (reach * 1.3), 0.2, 1.0); var d := (to.normalized() + Vector3.UP * 0.3).normalized()
		var r := Phys.receiver(n)
		if r and Phys.robot_of(n):
			if not done.has(r): done.append(r); Hit.deal(r, Hit.make(Hit.BLAST, amount * near, n.global_position, d, by, null, push * near))
		elif Phys.movable(n): Phys.push(n, d * minf(push * near, Phys.mass(n) * 14.0), n.global_position)

## A fire extinguisher that lost its valve: 13 kilos with a jet.
static func jet(t: InsideThing, dt: float) -> void:
	t.burn -= dt
	var up := t.global_basis.y
	t.apply_central_force(up * 560.0 + Vector3.UP * 60.0)
	t.apply_torque(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 5.0)
	if t.burn <= 0.0: t.burn = 0.0
