class_name FinishCase
extends TestCase
## A yard with the real exo, driven by script through the real two hands (core/hands.gd), and
## things to pull to pieces.

var place: Node3D
var exo: Exo
var moves: RipMoves
var want := ExoInput.new()

func start(at := Vector3.ZERO, yaw := 0.0) -> void:
	if place != null:
		place.free()
		await get_tree().physics_frame
	place = yard(false)
	exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	exo.position = at
	place.add_child(exo)
	exo.eye.yaw = yaw
	want.clear()
	exo.brain = func(i: ExoInput, _dt: float) -> void: i.take(want)
	moves = exo.moves as RipMoves
	await ticks(10)

## A box robot 3.4 m tall that looks at +Z: at an exo that stands in front of it and looks at -Z.
func brute(at := Vector3.ZERO, yaw := PI) -> TestBrute:
	var r := TestBrute.new()
	r.position = at
	r.rotation.y = yaw
	place.add_child(r)
	return r

func crate(at: Vector3, kg: float, size := 0.8) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = kg
	b.collision_layer = Layers.LOOSE
	b.collision_mask = Layers.LOOSE_MASK
	b.add_to_group(&"loose")
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3.ONE * size
	c.shape = s
	b.add_child(c)
	b.position = at
	place.add_child(b)
	return b

## Turns the eye to a place at once.
func look_at_point(p: Vector3) -> void:
	var d := (p - exo.eye.eye_now()).normalized()
	exo.eye.yaw = atan2(-d.x, -d.z)
	exo.eye.pitch = asin(clampf(d.y, -1.0, 1.0))

static func middle(b: RigidBody3D) -> Vector3:
	return b.global_transform * b.center_of_mass

## Presses the left hand's button (`plate` in the exo's input is `guard`) for some ticks.
func guard(n := 3) -> void:
	want.plate = true
	await ticks(n)
	want.plate = false

func click(n := 3) -> void:
	want.pile = true
	await ticks(n)
	want.pile = false

## Waits until `what` is true, for at most `most` ticks. Answers how many it took, or -1.
func until(what: Callable, most := 240) -> int:
	for i in most:
		if what.call():
			return i
		await ticks(1)
	return -1

## A robot that reels, and its right arm torn off: in the left hand.
func with_arm(at := Vector3(0, 0, 3.2)) -> RigidBody3D:
	await start(at)
	var r := brute()
	await ticks(5)
	r.stun(3.0)
	await ticks(2)
	look_at_point(middle(r.part(&"arm_r")))
	await ticks(4)
	await guard()
	await until(func() -> bool: return moves.holding() != null, 60)
	return moves.holding()
