extends TestCase
## The Landlord's entrance can be skipped at any moment, and nothing is shot away by it.

var scenes: Scenes
var exo: Node3D
var boss: Landlord


func _box(at: Vector3, kg: float, size: Vector3) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = kg
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	Game.home().add_child(b)
	Wreck.adopt(b, &"metal")
	return b


func _key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func run() -> void:
	yard(false)
	await ticks(2)
	Scenes.forced = true
	for skip_at: float in [2.4, -1.0]:
		await _once(skip_at)
	Scenes.forced = false


func _once(skip_at: float) -> void:
	for n: Node in [boss, exo, scenes]:
		if is_instance_valid(n):
			n.free()
	for n in Game.home().get_children():
		if n is SquareHole or n is RigidBody3D:
			n.free()
	await ticks(2)
	exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	exo.position = Vector3(0, 0.1, 40)
	add_child(exo)
	scenes = Scenes.new()
	add_child(scenes)
	boss = Game.spawn(&"landlord", Vector3.ZERO)
	await ticks(3)
	# Loose things on the square, where the house comes up: a grid of crates and two "cars".
	var things: Array[RigidBody3D] = []
	for x: float in [-3.0, -1.5, 0.0, 1.5, 3.0]:
		for z: float in [-3.0, -1.0, 1.0, 3.0, 4.6]:
			things.append(_box(Vector3(x, 0.4 + 0.3 * absf(x), z), 300.0, Vector3(0.8, 0.8 + 0.6 * absf(x), 0.8)))
	things.append(_box(Vector3(-2.2, 0.7, -2.0), 1200.0, Vector3(1.8, 1.4, 4.2)))
	things.append(_box(Vector3(2.4, 0.7, 2.4), 1200.0, Vector3(1.8, 1.4, 4.2)))
	await ticks(40)
	var top := {}
	for b in things:
		top[b] = 0.0
	scenes.landlord_arrives(boss)
	var skipped_at := -1.0
	var frames := 0
	while scenes.now:
		if skip_at >= 0.0 and scenes._t >= maxf(skip_at, scenes.now.hold + 0.02):
			skipped_at = scenes._t
			_key(KEY_SPACE, true)
			await ticks(2)
			_key(KEY_SPACE, false)
			skip_at = 99.0
		await get_tree().process_frame
		frames += 1
		for b in things:
			if is_instance_valid(b):
				top[b] = maxf(top[b], b.linear_velocity.length())
	for i in 90:
		await ticks(1)
		for b in things:
			if is_instance_valid(b):
				top[b] = maxf(top[b], b.linear_velocity.length())
		if i < 4:
			var worst := 0.0
			for b in things:
				if is_instance_valid(b):
					worst = maxf(worst, b.linear_velocity.length())
			pass
	var fast := 0
	var worst_all := 0.0
	var far := 0.0
	for b in things:
		if top[b] > 30.0:
			fast += 1
		worst_all = maxf(worst_all, top[b])
		if is_instance_valid(b):
			far = maxf(far, b.global_position.length())
	var when := "Entrance skipped at %.1f s" % skipped_at if skipped_at >= 0.0 else "Entrance played to its end"
	check(worst_all < 60.0, "%s: nothing on the square is shot away (fastest %.0f m/s)" % [when, worst_all])
