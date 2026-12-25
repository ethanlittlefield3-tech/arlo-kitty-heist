class_name HandsCase
extends ExoCase
## The real exo with the real buttons: `Input.action_press`, nothing driven by script.

var moves: FakeMoves

func start(at := Vector3.ZERO, yaw := 0.0) -> void:
	for a: StringName in [&"guard", &"pile", &"grapple", &"tether", &"puck", &"resonator", &"jump", &"thrust"]:
		Input.action_release(a)
	await super.start(at, yaw)
	exo.brain = Callable()
	moves = null
	await ticks(2)

func down(a: StringName) -> void:
	Input.action_press(a)

func up(a: StringName) -> void:
	Input.action_release(a)

func press(a: StringName, n := 3) -> void:
	down(a)
	await ticks(n)
	up(a)

func aim_at(p: Vector3) -> void:
	var d := (p - exo.eye.eye_now()).normalized()
	exo.eye.yaw = atan2(-d.x, -d.z)
	exo.eye.pitch = asin(clampf(d.y, -1.0, 1.0))

func with_moves() -> void:
	moves = FakeMoves.new()
	exo.hands.moves = moves

## Stands in for the finishing moves: offers what a test tells it to, and takes a while over it.
class FakeMoves extends RefCounted:
	var offers := {}
	var went: Array[Dictionary] = []
	var until := 0

	func offer(hand: StringName) -> Dictionary:
		return offers.get(hand, {})

	func go(o: Dictionary) -> void:
		went.append(o)
		until = Engine.get_physics_frames() + 24

	func busy() -> bool:
		return Engine.get_physics_frames() < until
