extends ExoCase
## Over a kerb: the feet go up at once, the picture and the body come after them softly.

## Runs before or after the suit's own tick.
class Watcher extends Node:
	var look: Callable
	func _physics_process(_dt: float) -> void:
		look.call()

var jump := Vector3.ZERO       ## the farthest the picture went from the end of a tick to the start of the next
var most := 0.0                ## the farthest the eye went up or down in one tick
var body_jump := 0.0           ## and the body, up or down, against the eye
var _end := Vector3.INF
var _hips := INF
var _eye_was := 0.0

func run() -> void:
	await _kerb(0.2, 1.0, "at a run")
	await _kerb(0.2, 0.35, "at a walk")
	await _kerb(0.55, 1.0, "at a high one")
	await _down_again(0.2)
	await _down_again(0.5)
	await _stairs()
	await _ramp()

func _eye() -> Vector3:
	return exo.feet_now + exo.eye.over.x

func _watched() -> void:
	jump = Vector3.ZERO
	body_jump = 0.0
	most = 0.0
	_end = Vector3.INF
	_hips = INF
	_eye_was = _eye().y
	var before := Watcher.new()
	before.process_physics_priority = -1000
	before.look = func() -> void: _end = _eye()
	var after := Watcher.new()
	after.process_physics_priority = 1000
	after.look = func() -> void:
		var d := exo.feet_was + exo.eye.over.x - _end
		if d.length() > jump.length():
			jump = d
	place.add_child(before)
	place.add_child(after)

## Walks until it is past `far`, and keeps the fastest tick of the eye and of the body under it.
func _go_to(far: float, n := 240) -> void:
	for i in n:
		await ticks(1)
		var y := _eye().y
		most = maxf(most, absf(y - _eye_was))
		_eye_was = y
		var drawn := exo.feet_was.lerp(exo.feet_now, Engine.get_physics_interpolation_fraction()) + exo.eye.over.x
		var h: float = exo.suit.lap.global_position.y - drawn.y
		if _hips != INF:
			body_jump = maxf(body_jump, absf(h - _hips))
		_hips = h
		if exo.global_position.z < far:
			break
	want.move = Vector2.ZERO

func _kerb(high: float, push: float, how: String) -> void:
	await start()
	box(Vector3(0, high * 0.5 - 0.5, -9.0), Vector3(8.0, high + 1.0, 12.0))
	_watched()
	want.move = Vector2(0, push)
	await _go_to(-5.5)
	check(exo.global_position.y > high - 0.03 and exo.global_position.z < -4.0, "%s it goes up a kerb of %.2f m by itself" % [how, high])
	check(jump.length() < 0.012, "the picture goes on where it was (it jumped %.3f m)" % jump.length())
	check(most < 0.03 + high * 0.13, "and comes up softly (%.3f m in the fastest tick)" % most)
	check(body_jump < 0.05, "its body comes up with the eye (%.3f m off in a tick)" % body_jump)

func _down_again(high: float) -> void:
	await start()
	box(Vector3(0, high * 0.5 - 0.5, 0), Vector3(8.0, high + 1.0, 8.0))
	exo.put(Transform3D(Basis.IDENTITY, Vector3(0, high + 0.02, 0)))
	await ticks(30)
	_watched()
	want.move = Vector2(0, 1.0)
	await _go_to(-9.0)
	check(exo.on_foot and exo.global_position.y < 0.05, "off a kerb of %.2f m it comes down on the road" % high)
	check(jump.length() < 0.012, "the picture goes on where it was (it jumped %.3f m)" % jump.length())
	check(most < 0.05 + high * 0.13, "and comes down softly (%.3f m in the fastest tick)" % most)
	check(body_jump < 0.06, "its body with it (%.3f m off in a tick)" % body_jump)

func _stairs() -> void:
	await start()
	for i in 14:
		box(Vector3(0, 0.1 * (i + 1) - 1.0, -4.0 - 0.6 * i), Vector3(6, 2.0, 0.6))
	_watched()
	want.move = Vector2(0, 1.0)
	await _go_to(-11.0)
	check(exo.global_position.y > 1.0, "it runs up a flight of steps (%.2f m)" % exo.global_position.y)
	check(jump.length() < 0.012, "without one flick of the picture (%.3f m)" % jump.length())
	check(most < 0.06, "and without a rattle (%.3f m in the fastest tick)" % most)

func _ramp() -> void:
	await start()
	var b := box(Vector3(0, 1.0, -9.0), Vector3(8.0, 0.4, 14.0))
	b.rotation.x = 0.3
	_watched()
	want.move = Vector2(0, 1.0)
	var low := 0.0
	for i in 200:
		await ticks(1)
		low = minf(low, exo.eye.over.x.y)
		if exo.global_position.z < -12.0:
			break
	want.move = Vector2.ZERO
	check(exo.global_position.y > 1.5, "it runs up a slope (%.2f m)" % exo.global_position.y)
	check(low > -0.12, "and the eye stays at its height over the ground there (%.3f m)" % low)
