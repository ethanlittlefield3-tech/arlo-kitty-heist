extends TestCase
## The play-test's own eyes: they have to see what is wrong, or a clean report means nothing.

const SWEEP := "a solid is moved far in one tick and shoves what it touches"

class Quiet extends PlayRun:
	func _ready() -> void:
		watch.run = self
		add_child(watch)
		add_child(clock)

func run() -> void:
	for f in DirAccess.get_files_at("res://tests/play/runs"):
		if f.ends_with(".gd"):
			var script := load("res://tests/play/runs/" + f) as GDScript
			check(script != null and script.can_instantiate(), "The run '%s' can start" % f.get_basename())
	var y := yard()
	await ticks(3)
	var r := Quiet.new()
	add_child(r)
	await ticks(3)
	check(r.notes.is_empty(), "An empty yard gives no notes")

	push_error("play-test tries its own ears")
	check(r.caught.list().any(func(e: Dictionary) -> bool: return e.text.contains("its own ears") and e.where.contains("test_tools.gd")), "An error is caught with the script line it came from")

	var b := RigidBody3D.new()
	b.add_to_group(&"loose")
	b.freeze = true
	b.position = Vector3(5, -9, 5)
	y.add_child(b)
	await ticks(20)
	check(_has(r, "a loose thing fell through the ground"), "A loose thing under the ground is noted")

	Game.exo.global_position = Vector3(0, -8, 0)
	await ticks(2)
	check(_has(r, "the exo fell through the ground"), "The exo under the ground is noted")

	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = Vector3.ONE * 24.0
	wall.add_child(c)
	wall.position = Vector3(30, 12, 0)
	y.add_child(wall)
	await ticks(2)
	Game.exo.global_position = Vector3(30, 10, 0)
	for i in 25:
		Game.exo.global_position = Vector3(30, 10, 0)
		await ticks(1)
	check(_has(r, "the exo is inside something solid"), "An exo inside a wall is noted")

	var block := AnimatableBody3D.new()
	block.sync_to_physics = false
	block.collision_layer = Layers.WORLD
	block.position = Vector3(-40, 5, 0)
	y.add_child(block)
	await ticks(3)
	block.position.x += 1.0
	await ticks(2)
	check(not _has(r, SWEEP), "A solid that moves fast is fine")
	block.position.x += 30.0
	await ticks(2)
	check(_has(r, SWEEP), "A solid that is somewhere else a tick later is noted: it shoves whatever it touches")

	var n := r.clock.numbers()
	check(n.ticks > 20 and n.physics.worst > 0.0, "The clock splits a tick into scripts and physics")
	r.queue_free()

func _has(r: PlayRun, what: String) -> bool:
	return r.notes.values().any(func(n: Dictionary) -> bool: return n.what == what)
